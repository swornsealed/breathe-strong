import Foundation
import WatchConnectivity
import WidgetKit

/// What the iPhone app has told the watch, and what the watch tells the program.
///
/// The iPhone app sends a small dictionary whenever something changes (WatchConnectivity's application context):
///   k     the watch's key for leaving "session done" notes (the same kind of key the Garmin app gets from a code)
///   m     his own airway numbers, "reps,hold,rest;..."
///   run   his day run
///   rank  his rank as the program names it ("Bronze 4"), or absent when ranks are off
///   done  the sessions finished today, e.g. ["routine"]
///   day   the day that list is for, "2026-05-30"
/// and a message {"start": "imt" | "routine" | "sing"} when he taps "Do it on my watch".
/// There is no code to type: the watch is paired with the iPhone already.
final class PhoneLink: NSObject, ObservableObject, WCSessionDelegate {
  static let shared = PhoneLink()
  static let group = "group.com.breathestrong.app"
  private static let base = "https://firestore.googleapis.com/v1/projects/breathe-strong-a0c3a/databases/(default)/documents/"

  @Published var run: Int?
  @Published var rank: String?
  @Published var done: Set<String> = []
  /// A session the iPhone asked the watch to take over.
  @Published var offered: Kind?

  private let store = UserDefaults(suiteName: PhoneLink.group) ?? .standard
  private var sending = false

  /// For screenshots only.
  var sample = false
  var linked: Bool { sample || store.string(forKey: "k") != nil }
  var numbers: String? { store.string(forKey: "m") }

  static func today() -> String {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f.string(from: Date())
  }

  func start() {
    load()
    guard WCSession.isSupported() else { return }
    WCSession.default.delegate = self
    WCSession.default.activate()
  }

  private func load() {
    run = store.object(forKey: "run") as? Int
    rank = store.string(forKey: "rank")
    let day = store.string(forKey: "day")
    done = day == PhoneLink.today() ? Set(store.stringArray(forKey: "done") ?? []) : []
  }

  private func take(_ c: [String: Any]) {
    if let k = c["k"] as? String, !k.isEmpty { store.set(k, forKey: "k") }
    if let m = c["m"] as? String { store.set(m, forKey: "m") }
    if let run = c["run"] as? Int { store.set(run, forKey: "run") }
    if let rank = c["rank"] as? String, !rank.isEmpty, rank.count <= 12 { store.set(rank, forKey: "rank") } else if c["run"] != nil { store.removeObject(forKey: "rank") }
    if let done = c["done"] as? [String], let day = c["day"] as? String {
      store.set(done, forKey: "done")
      store.set(day, forKey: "day")
    }
    DispatchQueue.main.async {
      self.load()
      WidgetCenter.shared.reloadAllTimelines()
      self.send()
    }
  }

  // MARK: WatchConnectivity

  func session(_ session: WCSession, activationDidCompleteWith state: WCSessionActivationState, error: Error?) {
    if !session.receivedApplicationContext.isEmpty { take(session.receivedApplicationContext) }
  }

  func session(_ session: WCSession, didReceiveApplicationContext context: [String: Any]) {
    take(context)
  }

  func session(_ session: WCSession, didReceiveMessage message: [String: Any]) {
    if let s = message["start"] as? String, let kind = Kind.from(note: s) {
      DispatchQueue.main.async { self.offered = kind }
    }
  }

  // MARK: Notes

  /// A finished session: counted on the watch at once, and left for the program to pick up.
  func finished(_ kind: Kind) {
    var list = store.stringArray(forKey: "done") ?? []
    if store.string(forKey: "day") != PhoneLink.today() { list = [] }
    if !list.contains(kind.note) { list.append(kind.note) }
    store.set(list, forKey: "done")
    store.set(PhoneLink.today(), forKey: "day")
    var q = store.array(forKey: "q") as? [[String]] ?? []
    if q.count < 30 { q.append([kind.note, PhoneLink.today()]) }
    store.set(q, forKey: "q")
    load()
    WidgetCenter.shared.reloadAllTimelines()
    send()
  }

  /// Send the oldest waiting note; its reply sends the next. Notes wait on the watch until it is online.
  func send() {
    guard !sending, let k = store.string(forKey: "k"), let q = store.array(forKey: "q") as? [[String]], let first = q.first,
          first.count == 2, let url = URL(string: PhoneLink.base + "watch/" + k + "/done") else { return }
    var fields: [String: Any] = ["s": ["stringValue": first[0]]]
    if !first[1].isEmpty { fields["d"] = ["stringValue": first[1]] }
    var req = URLRequest(url: url)
    req.httpMethod = "POST"
    req.setValue("application/json", forHTTPHeaderField: "Content-Type")
    req.httpBody = try? JSONSerialization.data(withJSONObject: ["fields": fields])
    sending = true
    URLSession.shared.dataTask(with: req) { _, response, _ in
      let code = (response as? HTTPURLResponse)?.statusCode ?? 0
      DispatchQueue.main.async {
        self.sending = false
        if code == 200 {
          var q = self.store.array(forKey: "q") as? [[String]] ?? []
          if !q.isEmpty { q.removeFirst() }
          self.store.set(q, forKey: "q")
          self.send()
        } else if code == 403 || code == 404 {
          // the program unlinked this watch: forget the key and the notes
          self.store.removeObject(forKey: "k")
          self.store.removeObject(forKey: "q")
        }
        // anything else (offline): keep the notes for next time
      }
    }.resume()
  }
}
