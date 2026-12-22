import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

// Small and medium Home Screen plus circular, rectangular and inline Lock Screen widgets.
// They only show what the app last saved for them in the shared app group
// (lib/widget_data.dart). Timeline entries handle local day changes,
// evening emphasis and the recorder status expiry on the device.
//
// The lock screen widgets never use the word "snore": anyone can see a lock
// screen.

let bsGroup = "group.com.breathestrong.app"

// MARK: - What the app saved

struct BSState {
  /// Latest score, band (0 quiet to 3 heavy) and evening (yyyy-MM-dd).
  var score: Int?
  var band: Int?
  var night: String?
  var recorderStarted: Date?

  /// The program, as it was on `day` (yyyy-MM-dd).
  var hasProgram = false
  var day = ""
  var started = false
  var done = 0
  var of = 4
  var next = ""
  var minutes: Int?
  var tomorrow: String?
  var firstSession: String?
  var firstMinutes: Int?
  /// Program week (1 to 52) and days in a row with a session done, as they were on `day`.
  var week = 0
  var streak = 0
  /// Rank as the program names it ("Bronze 2") and its tier, 0 Iron to 5 Diamond. Nil when ranks are off.
  var rank: String?
  var tier = 0

  static func load() -> BSState {
    var s = BSState()
    let d = UserDefaults(suiteName: bsGroup)
    if let n = json(d?.string(forKey: "night")) {
      s.score = n["score"] as? Int
      s.band = n["band"] as? Int
      s.night = n["night"] as? String
    }
    if let raw = d?.string(forKey: "recorderSince"), let seconds = Double(raw) {
      s.recorderStarted = Date(timeIntervalSince1970: seconds)
    }
    if let p = json(d?.string(forKey: "program")) {
      s.hasProgram = true
      s.day = p["day"] as? String ?? ""
      s.started = p["started"] as? Bool ?? false
      s.done = p["done"] as? Int ?? 0
      s.of = p["of"] as? Int ?? 4
      s.next = p["next"] as? String ?? ""
      s.tomorrow = p["tomorrow"] as? String
      s.firstSession = p["firstSession"] as? String
      s.firstMinutes = p["firstMinutes"] as? Int
      if let w = p["week"] as? Int, (1...520).contains(w) { s.week = w }
      if let r = p["streak"] as? Int, (0...366).contains(r) { s.streak = r }
      if let name = p["rank"] as? String, !name.isEmpty, name.count <= 12,
         let t = p["tier"] as? Int, (0...5).contains(t) {
        s.rank = name
        s.tier = t
      }
      if let m = p["minutes"] as? Int, (1...240).contains(m) { s.minutes = m }
    }
    return s
  }

  private static func json(_ text: String?) -> [String: Any]? {
    guard let data = text?.data(using: .utf8) else { return nil }
    return (try? JSONSerialization.jsonObject(with: data)) as? [String: Any]
  }

  static let dayFormat: DateFormatter = {
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    return f
  }()

  /// Never carry yesterday's exercise, duration or completed count into today.
  /// If the app was killed mid-night, bound the lifetime of its recorder status.
  func on(_ date: Date) -> BSState {
    var s = self
    if let start = recorderStarted, date < start || date >= start.addingTimeInterval(16 * 3600) {
      s.recorderStarted = nil
    }
    if day != BSState.dayFormat.string(from: date) {
      s.done = 0
      let havePreview = tomorrow == BSState.dayFormat.string(from: date)
      s.next = havePreview ? (firstSession ?? "") : ""
      s.minutes = havePreview ? firstMinutes : nil
      // The week may have turned over, and a run only stands if it reached yesterday.
      s.week = 0
      let yesterday = BSState.dayFormat.string(
        from: Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date)
      if day != yesterday { s.streak = 0 }
    }
    return s
  }

  var ready: Bool { hasProgram && started }
  var complete: Bool { ready && done >= of }
  var count: String { "\(done) of \(of) done" }
  var nextName: String? {
    guard ready, !complete, !next.isEmpty, !next.lowercased().contains("snor") else { return nil }
    return next
  }

  var sessionTitle: String {
    if !hasProgram { return "Open the app to begin" }
    if !started { return "Program starts soon" }
    if complete { return "All done today" }
    return nextName ?? "Today’s sessions"
  }

  var lockLine: String {
    if !ready { return "Breathe Strong" }
    if complete { return "All done today" }
    return nextName ?? "Today’s sessions"
  }

  var inlineLine: String {
    guard ready else { return lockLine }
    let today = complete ? "All done today" : "\(count) today"
    return week > 0 ? "Week \(week) · \(today)" : today
  }

  /// Second line of the wide lock screen widget: how long the next session
  /// takes and how many are left today.
  var lockDetail: String {
    if !ready { return "Open the app to begin" }
    if complete { return "\(of) of \(of) sessions done" }
    let left = max(of - done, 0)
    let rest = left == 1 ? "1 session left" : "\(left) sessions left"
    if nextName != nil, let m = minutes { return "\(m) min · \(rest)" }
    return rest
  }

  var runLine: String { streak == 1 ? "1 day run" : "\(streak) day run" }

  /// The rank's own metal, as the program colours it.
  var rankColor: Color {
    let hex: [UInt32] = [0x8D9299, 0xC98A5B, 0xA9ADB3, 0xE8B04B, 0xB9B6AE, 0x5FBAD6]
    let v = hex[min(max(tier, 0), 5)]
    return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
  }

  var bandName: String? {
    switch band {
    // Never the word "snoring": the owner wants the widget to say score only.
    case 0: return "Quiet"
    case 1: return "Light"
    case 2: return "Moderate"
    case 3: return "Heavy"
    default: return nil
    }
  }

  /// "Last night" when the latest recorded night is the one just gone.
  func nightTitle(on date: Date) -> String {
    guard let night = night else { return "No night yet" }
    let cal = Calendar.current
    let yesterday = BSState.dayFormat.string(
      from: cal.date(byAdding: .day, value: -1, to: date) ?? date)
    let today = BSState.dayFormat.string(from: date)
    return night == yesterday || night == today ? "Last night" : "Latest night"
  }
}

// MARK: - Timeline

struct BSEntry: TimelineEntry {
  let date: Date
  let state: BSState
}

struct BSProvider: TimelineProvider {
  func placeholder(in context: Context) -> BSEntry {
    var s = BSState()
    s.score = 8; s.band = 1; s.hasProgram = true; s.started = true
    s.done = 1; s.minutes = 12; s.next = "Airway routine"
    s.night = BSState.dayFormat.string(from: Date())
    s.day = s.night ?? ""
    return BSEntry(date: Date(), state: s)
  }

  func getSnapshot(in context: Context, completion: @escaping (BSEntry) -> Void) {
    if context.isPreview && !BSState.load().hasProgram {
      completion(placeholder(in: context))
    } else {
      completion(BSEntry(date: Date(), state: BSState.load().on(Date())))
    }
  }

  // Prebuild local evening and midnight transitions without a background fetch.
  func getTimeline(in context: Context, completion: @escaping (Timeline<BSEntry>) -> Void) {
    let now = Date()
    let state = BSState.load()
    let cal = Calendar.current
    let today = cal.startOfDay(for: now)
    var dates = [now]
    for offset in 0...2 {
      guard let day = cal.date(byAdding: .day, value: offset, to: today) else { continue }
      if day > now { dates.append(day) }
      if let evening = cal.date(bySettingHour: 18, minute: 0, second: 0, of: day),
         evening > now { dates.append(evening) }
    }
    if let end = state.recorderStarted?.addingTimeInterval(16 * 3600), end > now {
      dates.append(end)
    }
    let entries = Set(dates).sorted().map { BSEntry(date: $0, state: state.on($0)) }
    let refresh = cal.nextDate(after: now, matching: DateComponents(hour: 6),
                               matchingPolicy: .nextTime) ?? now.addingTimeInterval(86400)
    completion(Timeline(entries: entries, policy: .after(refresh)))
  }
}

// MARK: - Colours and the lungs mark

extension Color {
  /// A colour with a light and a dark value (0xRRGGBB), following the
  /// iPhone's appearance. The values are the program's own: its light page
  /// and its dark page.
  static func bs(_ light: Int, _ dark: Int) -> Color {
    func ui(_ hex: Int) -> UIColor {
      UIColor(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
              blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
    return Color(UIColor { $0.userInterfaceStyle == .dark ? ui(dark) : ui(light) })
  }

  // The home screen widget is the program's blue with white writing, the
  // same by day and by night (owner, Dec 2026).
  static let bsPage = bs(0x1A56B0, 0x1A56B0)
  static let bsInk = Color.white
  static let bsMuted = bs(0xCFE0F7, 0xCFE0F7)
  static let bsLine = Color.white.opacity(0.28)
  /// Filled buttons are white with blue writing; accent text is white.
  static let bsAccent = Color.white
  static let bsAccentText = Color.white
  /// The logo's blue disc, the same on both pages.
  static let bsLogo = bs(0x1A56B0, 0x1A56B0)

  /// A done mark and the "all done" tick, pale green on the blue.
  static let bsGreen = bs(0x9FF0C4, 0x9FF0C4)
  /// The quieter of the two buttons: a pale wash on the blue, white writing.
  static let bsTint = Color.white.opacity(0.18)
}

/// The two lobes, windpipe and branches of the app's mark, in whatever colour
/// the text around it has. Three layers, so that where they overlap they
/// simply cover each other.
struct Lungs: View {
  var body: some View {
    ZStack {
      LungsPart(part: 0)
      LungsPart(part: 1)
      LungsPart(part: 2)
    }
  }
}

/// One layer of the mark (0 the lobes, 1 the windpipe, 2 its branches), drawn
/// on the mark's 512 grid and fitted into the space given.
struct LungsPart: Shape {
  let part: Int

  func path(in rect: CGRect) -> Path {
    var p = Path()
    func lobe(_ m: CGFloat) {
      // m is 1 for the left lobe and -1 for its mirror image.
      func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: 256 + m * (x - 256), y: y) }
      p.move(to: pt(210, 140))
      p.addCurve(to: pt(143, 204), control1: pt(184, 134), control2: pt(160, 160))
      p.addCurve(to: pt(102, 350), control1: pt(124, 252), control2: pt(104, 308))
      p.addCurve(to: pt(128, 388), control1: pt(101, 374), control2: pt(110, 388))
      p.addCurve(to: pt(222, 382), control1: pt(160, 380), control2: pt(196, 378))
      p.addCurve(to: pt(232, 358), control1: pt(230, 380), control2: pt(232, 370))
      p.addCurve(to: pt(232, 246), control1: pt(232, 320), control2: pt(232, 282))
      p.addCurve(to: pt(210, 140), control1: pt(232, 196), control2: pt(229, 144))
      p.closeSubpath()
    }
    if part == 0 {
      lobe(1)
      lobe(-1)
    } else if part == 1 {
      p.addRoundedRect(in: CGRect(x: 239, y: 104, width: 34, height: 102),
                       cornerSize: CGSize(width: 17, height: 17))
    } else {
      var branches = Path()
      branches.move(to: CGPoint(x: 224, y: 240))
      branches.addLine(to: CGPoint(x: 256, y: 198))
      branches.addLine(to: CGPoint(x: 288, y: 240))
      p = branches.strokedPath(StrokeStyle(lineWidth: 26, lineCap: .round, lineJoin: .round))
    }

    // Fit the drawing (x 100 to 412, y 104 to 390) into the space.
    let box = CGRect(x: 100, y: 104, width: 312, height: 286)
    let k = min(rect.width / box.width, rect.height / box.height)
    let t = CGAffineTransform(translationX: rect.midX - box.midX * k, y: rect.midY - box.midY * k)
      .scaledBy(x: k, y: k)
    return p.applying(t)
  }
}

/// The blue disc with white lungs: the program's logo.
struct Mark: View {
  /// White disc with blue lungs, for sitting on the blue widget.
  var onBlue = false

  var body: some View {
    ZStack {
      Circle().fill(onBlue ? Color.white : Color.bsLogo)
      Lungs().foregroundColor(onBlue ? .bsLogo : .white).padding(3.5)
    }
  }
}

// MARK: - Lock screen, round

/// Today's four sessions as four arcs of a ring, filled as each is done,
/// around the same count shown in the other widgets.
struct RoundView: View {
  let state: BSState

  var body: some View {
    ZStack {
      AccessoryWidgetBackground()
      ForEach(0..<4, id: \.self) { i in
        Circle()
          .trim(from: CGFloat(i) / 4 + 0.035, to: CGFloat(i + 1) / 4 - 0.035)
          .stroke(style: StrokeStyle(lineWidth: 4.5, lineCap: .round))
          .rotationEffect(.degrees(-90))
          .opacity(state.ready && i < state.done ? 1 : 0.3)
          .padding(3)
      }
      if state.ready {
        Text("\(state.done)/\(state.of)")
          .font(.system(size: 18, weight: .bold, design: .rounded))
          .lineLimit(1)
          .minimumScaleFactor(0.8)
          .padding(.horizontal, 7)
      } else {
        Lungs().frame(width: 22, height: 19)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(state.ready
      ? "Breathe Strong. Today, \(state.count)"
      : "Breathe Strong")
  }
}

// MARK: - Lock screen, wide

/// Today at a glance: four blocks that fill in as the sessions are done,
/// and what is next.
struct WideView: View {
  let state: BSState

  var body: some View {
    VStack(alignment: .leading, spacing: 3) {
      Text(state.nextName.map { "Next: \($0)" } ?? state.lockLine)
        .font(.system(size: 15, weight: .bold))
        .privacySensitive()
      Text(state.lockDetail)
        .font(.system(size: 14, weight: .medium))
      if state.ready {
        Text(state.runLine).font(.system(size: 14, weight: .medium))
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.8)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .combine)
  }
}

// MARK: - Lock screen, day run

/// Days in a row with a session done. Sits beside the ring and the wide
/// widget so the three fill the row under the clock.
struct RunView: View {
  let state: BSState

  var body: some View {
    ZStack {
      AccessoryWidgetBackground()
      if state.ready, let rank = state.rank {
        VStack(spacing: 2) {
          Shield().frame(width: 19, height: 21)
          Text(rank).font(.system(size: 10, weight: .semibold))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 5)
      } else if state.ready {
        VStack(spacing: -1) {
          Text("\(state.streak)")
            .font(.system(size: 22, weight: .bold, design: .rounded))
          Text("day run")
            .font(.system(size: 10, weight: .semibold))
        }
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 5)
      } else {
        Lungs().frame(width: 22, height: 19)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(!state.ready ? "Breathe Strong"
      : state.rank.map { "Breathe Strong. Rank, \($0)" } ?? "Breathe Strong. \(state.streak) day run")
  }
}

/// The rank badge's outline: a plain shield.
struct Shield: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: r.midX, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.15))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.6))
    p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.6))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.15))
    p.closeSubpath()
    return p
  }
}

struct InlineView: View {
  let state: BSState

  var body: some View {
    Label(state.inlineLine, systemImage: "lungs.fill").privacySensitive()
  }
}

// MARK: - Home screen, medium

private enum Destination {
  static let app = URL(string: "breathestrong://widget/open")!
  static let next = URL(string: "breathestrong://widget/next")!
  static let sessions = URL(string: "breathestrong://widget/session")!
  static let record = URL(string: "breathestrong://widget/record")!
}

private struct ActionLabel: View {
  let title: String
  let primary: Bool
  var night = false

  var body: some View {
    HStack(spacing: 5) {
      if night { Image(systemName: "moon").accessibilityHidden(true) }
      Text(title).lineLimit(1).minimumScaleFactor(0.82)
    }
    .font(.system(size: 16, weight: .bold))
    .foregroundColor(primary ? .bsLogo : .white)
    .frame(maxWidth: .infinity, minHeight: 44)
    .background(primary ? Color.bsAccent : Color.bsTint,
                in: RoundedRectangle(cornerRadius: 13, style: .continuous))
  }
}

struct MediumView: View {
  let state: BSState
  let date: Date

  private var recording: Bool { state.recorderStarted != nil }
  private var evening: Bool { Calendar.current.component(.hour, from: date) >= 18 }
  private var preferNight: Bool { recording || state.complete || (state.ready && evening) }

  private var heading: String {
    if recording { return "Tonight" }
    if !state.ready { return "Breathe Strong" }
    if state.complete { return "Today" }
    if evening && state.done == 0 { return "Still time today" }
    return state.nextName == nil ? "Today" : "Up next"
  }

  private var summary: some View {
    HStack(spacing: 6) {
      if !state.ready { Mark(onBlue: true).frame(width: 21, height: 21).accessibilityHidden(true) }
      Text(heading).foregroundColor(state.complete ? .bsGreen : .bsAccentText)
        .layoutPriority(1)
      Spacer(minLength: 2)
      if state.ready {
        HStack(spacing: 4) {
          ForEach(0..<4, id: \.self) { i in
            Capsule().fill(i < state.done ? Color.bsGreen : Color.bsLine)
              .frame(maxWidth: 15).frame(height: 7)
          }
        }
        .frame(maxWidth: 62)
        .accessibilityHidden(true)
        // The rank sits under the bloke on the left, so this corner counts the sessions.
        Text(state.count).foregroundColor(.bsMuted).layoutPriority(1)
      }
    }
    .font(.system(size: 15, weight: .bold))
    .accessibilityElement(children: .combine)
  }

  private var title: some View {
    HStack(spacing: 6) {
      Text(state.sessionTitle)
        .font(.system(size: 24, weight: .bold))
        .foregroundColor(.bsInk)
        .minimumScaleFactor(0.72)
      Spacer(minLength: 0)
      if state.complete {
        Image(systemName: "checkmark.circle.fill").foregroundColor(.bsGreen)
      } else if state.nextName != nil, let minutes = state.minutes {
        Label("\(minutes) min", systemImage: "clock")
          .font(.system(size: 16, weight: .semibold))
          .foregroundColor(.bsMuted)
          .fixedSize()
      }
    }
    .accessibilityElement(children: .combine)
  }

  private var nightLine: some View {
    HStack(spacing: 6) {
      Image(systemName: "moon").foregroundColor(.bsMuted).accessibilityHidden(true)
      if recording {
        Text("Recording in progress").foregroundColor(.bsMuted)
      } else if let score = state.score {
        Text(state.nightTitle(on: date)).foregroundColor(.bsMuted)
        Text(state.bandName.map { "Score \(score) · \($0)" } ?? "Score \(score)")
          .fontWeight(.semibold)
          .foregroundColor(.bsInk)
      } else {
        Text(state.ready ? "No night recorded yet" : "Record a night to see your score")
          .foregroundColor(.bsMuted)
      }
    }
    .font(.system(size: 16))
    .privacySensitive()
    .accessibilityElement(children: .combine)
  }

  /// The bloke on his white panel, lungs in the rank's colour, the rank named under him.
  private var bloke: some View {
    Link(destination: Destination.app) {
      VStack(spacing: 3) {
        BlokeView(pose: state.complete ? .thumbs : (recording || evening ? .evening : .ready),
                  lungs: state.rank == nil ? nil : state.rankColor)
          .frame(maxHeight: .infinity)
        if let rank = state.rank {
          Text(rank)
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(Color(red: 0.16, green: 0.2, blue: 0.27))
        }
      }
      .padding(.horizontal, 5).padding(.top, 6).padding(.bottom, 5)
      .frame(width: 74)
      .frame(maxHeight: .infinity)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(state.rank.map { "Rank, \($0)" } ?? "Breathe Strong")
    }
  }

  var body: some View {
    HStack(spacing: 10) {
      if state.ready { bloke }
      main
    }
    .lineLimit(1)
    .minimumScaleFactor(0.82)
  }

  private var main: some View {
    VStack(alignment: .leading, spacing: 0) {
      // Tapping the session title follows the same guarded path as tapping
      // the next session in Train. The separate list button stays available.
      Link(destination: state.nextName == nil ? Destination.app : Destination.next) {
        VStack(alignment: .leading, spacing: 3) {
          summary
          title
        }
      }
      Spacer(minLength: 2)
      nightLine
      Spacer(minLength: 4)
      HStack(spacing: 8) {
        Link(destination: state.ready ? Destination.sessions : Destination.app) {
          ActionLabel(title: state.ready ? "Sessions" : "Open app", primary: !preferNight)
        }
        Link(destination: Destination.record) {
          ActionLabel(title: recording ? "Recorder" : (state.ready ? "Record" : "Record tonight"),
                      primary: preferNight, night: true)
        }
      }
    }
  }
}

// MARK: - Home screen, small

/// The bloke with his rank above and today's count below.
struct SmallView: View {
  let state: BSState
  let date: Date

  private var evening: Bool { Calendar.current.component(.hour, from: date) >= 18 }
  private var line: String {
    if !state.ready { return "Open the app to begin" }
    return state.complete ? "All done today" : state.count
  }

  var body: some View {
    VStack(spacing: 6) {
      // One white panel: his rank and day run on the left, the bloke standing on the right.
      HStack(alignment: .center, spacing: 4) {
        VStack(alignment: .leading, spacing: 3) {
          if state.ready, let rank = state.rank {
            Shield().fill(state.rankColor).frame(width: 17, height: 20)
            Text(rank).font(.system(size: 15, weight: .bold))
          } else {
            Mark().frame(width: 24, height: 24)
          }
          if state.ready && state.streak > 1 {
            Text("\(state.streak) day run")
              .font(.system(size: 12, weight: .semibold))
              .foregroundColor(Color(red: 0.36, green: 0.4, blue: 0.47))
          }
        }
        .foregroundColor(Color(red: 0.16, green: 0.2, blue: 0.27))
        .frame(maxWidth: .infinity, alignment: .leading)
        BlokeView(pose: state.complete ? .thumbs : (state.recorderStarted != nil || evening ? .evening : .ready),
                  lungs: state.ready && state.rank != nil ? state.rankColor : nil)
          .frame(maxHeight: .infinity)
      }
      .padding(.leading, 10).padding(.trailing, 6).padding(.top, 6)
      .frame(maxWidth: .infinity, maxHeight: .infinity)
      .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.white))
      Text(line)
        .font(.system(size: 15, weight: .bold))
        .foregroundColor(state.complete ? .bsGreen : .bsInk)
    }
    .lineLimit(1)
    .minimumScaleFactor(0.75)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Breathe Strong. " + (state.ready ? (state.rank.map { "Rank, \($0). " } ?? "") : "") + line)
  }
}

// MARK: - The bloke

/// The program's character, from the owner's character sheets. Three poses, each with a
/// second picture of just his lungs so they can take the rank's colour. The pictures are
/// kept in this file (at the end) so the widget needs no asset catalogue.
enum BlokePose {
  case ready, thumbs, evening

  var pictures: (base: UIImage, lungs: UIImage)? {
    switch self {
    case .ready: return BlokePose.readyPictures
    case .thumbs: return BlokePose.thumbsPictures
    case .evening: return BlokePose.eveningPictures
    }
  }

  private static func load(_ base: String, _ lungs: String) -> (base: UIImage, lungs: UIImage)? {
    guard let a = Data(base64Encoded: base), let b = Data(base64Encoded: lungs),
          let one = UIImage(data: a, scale: 3), let two = UIImage(data: b, scale: 3) else { return nil }
    return (one, two)
  }

  private static let readyPictures = load(blokeReadyPNG, blokeReadyLungsPNG)
  private static let thumbsPictures = load(blokeThumbsPNG, blokeThumbsLungsPNG)
  private static let eveningPictures = load(blokeEveningPNG, blokeEveningLungsPNG)
}

struct BlokeView: View {
  let pose: BlokePose
  /// Nil leaves his lungs white.
  let lungs: Color?

  var body: some View {
    ZStack {
      if let p = pose.pictures {
        Image(uiImage: p.base).resizable().scaledToFit()
        if let colour = lungs {
          Image(uiImage: p.lungs).renderingMode(.template).resizable().scaledToFit()
            .foregroundColor(colour)
        }
      }
    }
    .accessibilityHidden(true)
  }
}

// MARK: - The widget

struct BSWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: BSEntry

  var body: some View {
    content.widgetURL(family == .systemMedium || !entry.state.ready
      ? Destination.app : Destination.sessions)
  }

  @ViewBuilder private var content: some View {
    switch family {
    case .accessoryCircular:
      RoundView(state: entry.state).bsBackground(Color.clear)
    case .accessoryRectangular:
      WideView(state: entry.state).bsBackground(Color.clear)
    case .accessoryInline:
      InlineView(state: entry.state).bsBackground(Color.clear)
    case .systemSmall:
      SmallView(state: entry.state, date: entry.date).bsBackground(Color.bsPage)
    default:
      MediumView(state: entry.state, date: entry.date).bsBackground(Color.bsPage)
    }
  }
}

extension View {
  /// iOS 17 wants the background handed over separately; earlier versions
  /// take it as part of the view.
  @ViewBuilder func bsBackground(_ color: Color) -> some View {
    if #available(iOSApplicationExtension 17.0, *) {
      self.containerBackground(color, for: .widget)
    } else {
      self.padding(color == .clear ? 0 : 16).background(color)
    }
  }
}

struct BreatheWidgets: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BreatheStrong", provider: BSProvider()) { entry in
      BSWidgetView(entry: entry)
    }
    .configurationDisplayName("Breathe Strong")
    .description("See your next session and today’s progress.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
  }
}

/// The day run on its own, so it can sit on the lock screen next to the ring.
struct BreatheRunWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BreatheStrongRun", provider: BSProvider()) { entry in
      RunView(state: entry.state)
        .bsBackground(Color.clear)
        .widgetURL(URL(string: "breathestrong://widget/open")!)
    }
    .configurationDisplayName("Rank")
    .description("Your rank, or your day run if ranks are off.")
    .supportedFamilies([.accessoryCircular])
  }
}

// MARK: - The night in progress, on the lock screen

/// What the lock screen card shows while a night is being recorded. The app
/// has the same few lines (ios/Runner/AppDelegate.swift); the two must stay
/// identical.
@available(iOS 16.1, *)
struct NightActivityAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    /// "settling", "waiting", "recording", "paused" or "done".
    var phase: String
    var started: Date
    /// When a countdown ends (settling and waiting).
    var until: Date?
    var ended: Date?
  }
}

extension Color {
  static let nightCard = Color(red: 0x1D / 255, green: 0x22 / 255, blue: 0x30 / 255)
  static let nightMuted = Color(red: 0xAE / 255, green: 0xB8 / 255, blue: 0xC9 / 255)
  static let nightSky = Color(red: 0x8F / 255, green: 0xBB / 255, blue: 0xFF / 255)
  static let nightWarm = Color(red: 0xF0 / 255, green: 0xA4 / 255, blue: 0x69 / 255)
  static let nightRed = Color(red: 0xFF / 255, green: 0x5B / 255, blue: 0x4F / 255)
}

/// A countdown to `until` that the phone keeps running by itself.
struct NightCountdown: View {
  let until: Date?

  var body: some View {
    if let until = until, until > Date() {
      Text(timerInterval: Date()...until, countsDown: true)
        .monospacedDigit()
    } else {
      Text("0:00").monospacedDigit()
    }
  }
}

/// The few characters beside the logo at the top of the screen.
struct NightShort: View {
  let state: NightActivityAttributes.ContentState
  let stale: Bool

  var body: some View {
    Group {
      switch state.phase {
      case "settling", "waiting":
        NightCountdown(until: state.until)
          .frame(maxWidth: 44)
          .foregroundColor(.nightSky)
      case "paused":
        Text("Paused").foregroundColor(.nightWarm)
      case "done":
        Text("Done")
      default:
        if stale {
          Text("On")
        } else {
          Text(state.started, style: .timer)
            .monospacedDigit()
            .multilineTextAlignment(.trailing)
            .frame(maxWidth: 64)
        }
      }
    }
    .font(.system(size: 14, weight: .semibold))
    .lineLimit(1)
  }
}

/// The card itself. It says that a night is being recorded and for how
/// long, and nothing about what has been heard.
struct NightCard: View {
  let state: NightActivityAttributes.ContentState
  let stale: Bool
  var header = true

  static let clock: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .none
    f.timeStyle = .short
    return f
  }()

  var lasted: String {
    let minutes = max(0, Int((state.ended ?? Date()).timeIntervalSince(state.started) / 60))
    return minutes >= 60 ? "\(minutes / 60)h \(minutes % 60)m" : "\(minutes)m"
  }

  var detail: String {
    switch state.phase {
    case "settling": return "Measuring the room. The phone buzzes when it’s done."
    case "waiting": return "Nothing is kept yet. Recording starts by itself."
    case "paused": return "Recording picks up again by itself."
    case "done":
      return "\(lasted) · \(NightCard.clock.string(from: state.started)) to "
        + NightCard.clock.string(from: state.ended ?? Date())
    default:
      return stale
        ? "Open Breathe Strong to see how long."
        : "Started \(NightCard.clock.string(from: state.started))"
    }
  }

  var body: some View {
    VStack(alignment: .leading, spacing: 5) {
      if header {
        HStack(spacing: 8) {
          Mark().frame(width: 20, height: 20)
          Text("Breathe Strong")
            .font(.system(size: 13, weight: .bold))
            .foregroundColor(.nightMuted)
          Spacer(minLength: 4)
          if state.phase == "recording" && !stale {
            Circle().fill(Color.nightRed).frame(width: 9, height: 9)
            Text("Recording")
              .font(.system(size: 13, weight: .bold))
              .foregroundColor(.nightMuted)
          } else if state.phase == "paused" {
            Text("Paused")
              .font(.system(size: 13, weight: .bold))
              .foregroundColor(.nightWarm)
          }
        }
      }

      Group {
        switch state.phase {
        case "settling":
          HStack(spacing: 6) {
            Text("Stay quiet ·")
            NightCountdown(until: state.until)
          }
        case "waiting":
          HStack(spacing: 6) {
            Text("Say goodnight ·")
            NightCountdown(until: state.until)
          }
        case "paused":
          Text("Microphone in use")
        case "done":
          Text("Night recorded")
        default:
          if stale {
            Text("Recording the night")
          } else {
            Text(state.started, style: .relative)
          }
        }
      }
      .font(.system(size: 28, weight: .heavy))
      .lineLimit(1)
      .minimumScaleFactor(0.6)

      Text(detail)
        .font(.system(size: 14, weight: .medium))
        .foregroundColor(.nightMuted)
        .lineLimit(2)
        .minimumScaleFactor(0.8)

      if state.phase == "settling", let until = state.until, until > state.started {
        ProgressView(timerInterval: state.started...until, countsDown: false) {
          EmptyView()
        } currentValueLabel: {
          EmptyView()
        }
        .tint(.nightSky)
      } else if state.phase == "done" {
        Link(destination: URL(string: "breathestrong://widget/night")!) {
          NightButton(text: "See my night", fill: Color.bsLogo)
        }
      } else if state.phase != "settling" && state.phase != "waiting" {
        Link(destination: URL(string: "breathestrong://widget/stop")!) {
          NightButton(text: "Stop and see my night", fill: Color.white.opacity(0.14))
        }
      }
    }
    .foregroundColor(.white)
    .frame(maxWidth: .infinity, alignment: .leading)
  }
}

struct NightButton: View {
  let text: String
  let fill: Color

  var body: some View {
    Text(text)
      .font(.system(size: 16, weight: .bold))
      .foregroundColor(.white)
      .frame(maxWidth: .infinity)
      .frame(height: 38)
      .background(RoundedRectangle(cornerRadius: 12, style: .continuous).fill(fill))
  }
}

struct NightActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: NightActivityAttributes.self) { context in
      NightCard(state: context.state, stale: context.isStale)
        .padding(.horizontal, 16)
        .padding(.vertical, 13)
        .activityBackgroundTint(Color.nightCard)
        .activitySystemActionForegroundColor(Color.white)
        .widgetURL(URL(string: "breathestrong://widget/record"))
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          Mark().frame(width: 26, height: 26)
        }
        DynamicIslandExpandedRegion(.trailing) {
          NightShort(state: context.state, stale: context.isStale)
        }
        DynamicIslandExpandedRegion(.bottom) {
          NightCard(state: context.state, stale: context.isStale, header: false)
        }
      } compactLeading: {
        Mark().frame(width: 20, height: 20)
      } compactTrailing: {
        NightShort(state: context.state, stale: context.isStale)
      } minimal: {
        Mark().frame(width: 20, height: 20)
      }
      .widgetURL(URL(string: "breathestrong://widget/record"))
    }
  }
}

@main
struct BreatheBundle: WidgetBundle {
  var body: some Widget {
    BreatheWidgets()
    BreatheRunWidget()
    NightActivityWidget()
  }
}

// MARK: - The bloke's pictures (PNG, base64)

private let blokeReadyPNG = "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"
private let blokeReadyLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAAKcAAAEqCAQAAADaRojVAAAFfklEQVR42u3bPYgcdRyH8Wdm9xJjIYkQFJVoUCSEqFipoBGCQizERkGMEKJFULGwVrCwsBC0ECxVBAshjYKF5KUQFAtRNILaKMiJIkR8vVzuZv5fi5tcLrnbxBDZnTXPk+a4W8Ls537z9p+9Kth/Vy2BnHLKaXLKKafJKaeccpqccsppcsopp8kpp5xympxyymlyyimnySmnnHKanHLKaXLKKafJKaeccpqccsppcsopp8kpp5xympxyymlyyimnySmnnHKanHLKaXLKKaecJqeccpqccsppcsopp5wmp5xympxyymlyyimnnCannHKanHLKaXLKKaecJqeccpqccsppcsopp5wmp5xympxjbTjFQxDStw2rMn2Y1TJj1TfQeioxt3GEQ2wjVE7nhWFWbOIgtwJfcQ+/QJ8mdNqms6ZwC7fSsMAOrif9egf11O3qMEOoGFDY3K/ZnM4LpZaKCqi5wuvOCyvAHG13Ctos54Vz/sxP3SXSdXJeOOcsP3RfbTztjO9d0Xk06DhrFjjWfW99NxJL90cDWqfz353Pa1paWgpDYLGbziFQUQgbgbYjl/Oc90GFu3iRZ9nCCWC2u2SqgXAtb3KUd7l3+RQ1yYNRz/9VqVLnpRxPknybm1Ll/pS0SQ6GXJqPslST50OGqSa3tdOAOcg7SUoWciLJ4ZAbMp90Xz+eZD4lTZokr4TUco7CHGaYN5MspE2StEl25pJuVj9InS+6SU3aLCR5YZITWvf8qNnwNHtpGHZbWgj7mGcGgE0U1i0fL2uGtDzHIzQTe189ns06ZHt+T9tN38np/DJvpUmbZC4H8keSsuLnbX7I1knt8v1doKuoGHCQu8/zAqhhyIfsZpF2/Msj/d3ZawoPsZNmFWYBvmYvd/M685RVNyaL7OQxmolcNPX6NHS0271XVpL8kWu6V72aZPGMV7QpOZYtk9jh+zqdA8IedlDW3MKfmaVmHTWHu9eePtctl/MMg/HPZ93T42ZhA/vJql15qY2sp1AorOvuj1YfKPZzNe2431/d0+NmuJPbKSNOQvXyPK5bcz2+Jmxgv/fsp04291GtOXkrZ3hpnWmt55kV8NCqw8BFyhnW8/A5ty4wckmuorCVB8l4lyDrXu7qsINN54A8uTJ/YsWuv5KzZcjNjPnRXF85d3MJZeSuXi9zfs6PZ1lu3sWG8S7a9ZGzAm48y44c/qIAhZpjHB/xWaWacBubz3H8/d9zVjTAZSO3raHi7RWLHO9RjbicmsATpD5OZ4ANI37WMmCeA8tQFa/xG8MRk1y8UFpqYQRmRc2TfEZN2+3uszzKHAOaNX4ttdO5dGkzt+qOqNAwoOJJ3ljxzLKl5n32Mc+Q9rQ1pEVqPuXYmD+02MPFj0HInm4FvqSkdOvsyfd5IKxaaa9C7lh+YrSQJk1OJFnMru5/u8gfblQhB85YJ/olL+fKETx1yEz25FB+XX79j3li/GtK/Vw+rqgY8hSPsZXCIp/wPkf4htEfTTj5/VvYzlXMMMvHfDeBDe/1x2VnuIwZ/uTvjqyc5Ti4dK4vaxDLyclPfpyiyb+67BlQdeu4ZfyXSf3/MHe14h59CprGv9zocf6ZlpxyymlyyimnySmnnHKanHLKaXLKKafJKaeccpqccsppcsopp8kpp5xympxyymlyyimnySmnnHKanHLKaXLKKafJKaeccpqccsppcsopp8kpp5xympxyymlyyimnnBLIKaecJqeccpqccsopp8kpp5wmp5xympxyyimnySmnnCannHKanHLKKafJKaecJqeccpqccsopp8kpp5wmp5xympxyyimnySmnnCannHKanHLKKafJKaecJqeccsppcsopp8kpp5wmp5xyymn/Uf8AurDuZ83QnrYAAAAASUVORK5CYII="
private let blokeThumbsPNG = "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"
private let blokeThumbsLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAALAAAAEqCAQAAAAfNBJEAAAFmElEQVR42u3bT4iUZRzA8e/zvjO7mkltyoZifyRSA+kQBeZFEiI0SPt7KKiICJSK6FDQIejg0YMQ0bFDd+0SSZBGgRjYoYjCDhZpJpoVrWu7877vr8O+Tq47sxStvTP2/c5lmfcdZvjMs8/7zvPOpMAuZ5kEAgtsAgsssAkssMAmsMAmsMACm8ACC2wCCyywCSywCSywwCawwAKbwAKbwAILbAILLLAJLLDAJrDAJrDAApvAAgtsAgtsAgsssAkssMAmsMACm8ACm8ACC2wCCyywCSywCSywwCawwAKbwAILbAILbAILLLAJLLDAJrDAJrDAApvAAgtsAgsssAkssAkssMAmsMACm8ACm8ACC2wCCyywXaHA+ZXx5qcY6FdHOIIvV5tZSZAEvhyvqc1b7Od9bieGfaIYvCmiRcEmDlKSc4BtnCOGeaIYzPFxDUFBxUZuoBruaWIwgUsSOcEoV4HAC1+ny7rMg9xCF8D57sFtvL5H4AUFPsWp+hx4qSN4YT9YzLAe5/uaetFFW5LA//bDcRDkZExyZhZwRtTbBP4XY7ekTUZBC5iogROQqBhhJYsoyYZtHGcDwhsEz3GQD9jKNIkj0B2vJbfxMd9xiMephu60LZq/ZUG0492YqYpHg7gniigj4vUgVsQPEVFGRMTuIPJIwbDcsoEYvYt5jyfoUNIhsYdFHKNDAtrAI6yiQ0ZFwcvsoRymMZw1zpuT8w5b6NAip03JCrZxup4KxoCn6sNbRs40L7KLivawIGeNP3/BLh6jQ6smC4ItnKMFwHpgrIuZaFPyGjvoDMsqW7OraTklm/mQiryLGCR+5hh3kEgUHOUWRi96TAVMsJGvyKgEnn/0Jq7jE9ZS/qMz3IIWh7iPSarB/xjd5D9aouQl1lLM4a2AT7mXdexmes44bVFwN08PycGu0ZOzdTERVVQxuyoivo1r6/3ejIjOJXuUUcbJWB4pMk/T+o9feIUlPcZhAEf5lYxRMr7usZ6WUXI9zw/DNbumgHNK1rK951ucgBtpUVFRsaTP42EHyykH/Wwia2xmgocZ6wt0dff+qs/rrhjnQUdwvyoST84zRbVmHfD6fQJ81rOI/s+6gdWkvs9fdP+a7LO8k4BbuZNqsBcxmwHOgW2MXMQ4FzjqieQ4BXmPkZooGGMTA/79uqyhCQJumnePKSqgBA5zos9MmxHcRT7P2/Q/BU6ULGU1/VZ2K4KjlECQcZqf+nz1JCOxlfHBPllrBhjGubnvsweJvfy14P42qeehLhEsZRQE7sfcqw4tPmdfjTqD/QUtpuc54XOKmNMEZ3viFLSZZCe/19eXg4zfeIYzjDA9Z/9gqp5KBL5kCviFk1Sz/vGDgpIWp3iIw+TdbSUZR3iAbxghUVHWW4I/yNjLjwP+Wa6RJZA8iFcjYiqKqKKMMqbrZZy9sabefun+y+KNONld7OlEGRHHY32PvQfq1tQTp8hj36wVsvOxP7Z319l6rb0Ry+OF+ChORETEVByIDcGgXwBtasE9EbTYyf2soMOXHOYInzHz/YiqzyMubFnDKhZzlkP1msRA19wVjQu/v8i6Z7nZPCsPFx6TzbqKMQQXjZq8ZJTIKLt/8TcvAKX6FsNwwWjQf2V0BeQPEQUW2AQWWGATWGCBTWCBTWCBBTaBBRbYBBZYYAkEFtgEFlhgE1hggU1ggU1ggQU2gQUW2AQWWGATWGATWGCBTWCBBTaBBTaBBRbYBBZYYBNYYIFNYIFNYIEFNoEFFtgEFtgEFlhgE1hggU1ggQU2gQU2gQUW2AQWWGATWGATWGCBTWCBBTaBBRbYBBbYBBZYYBNYYIFNYIFNYIEFNoEFFtgEFlhgE1hgE1hggU1ggQU2gQU2gQUW2AQWWGATWGCBTWCBTWCBBTaBBRbYBBbYBP5P+hPyKgti29m8FQAAAABJRU5ErkJggg=="
private let blokeEveningPNG = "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"
private let blokeEveningLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAAJkAAAEkCAQAAACWdlsuAAAFTElEQVR42u3avYtcVRzG8e+5M7tryBIVDBJFfCFKgqKIYKH4ghIVfEO08g0tbARtLPwTbAwoKGKRykIQlIidCtoo2FioKGosfEFFJREjms3cOY9FbkY32dHV2Qh39/tsMcPMMLP3M+fc8/uduSWYf5dGAskkk0wyyYxkkkkmmWRGMskkk0wyI5lkkkkmmWRGMskkk0wyI5lkkkkmmZFMMskkk8xIJplkkkkmmZFMMskkk8xIJplkkklmJJNMMskkM5JJJplkkklmJJNMMskkM5JJJplkkhnJJJNMMsmMZJJJJplkkhnJJJNMMsmMZJJJJplkRjLJJJNMMsmMZJJJJplkRjLJJJNMsl4ez/BEH1PJegIrZNmto2wVYJfwOOcTiqNsNV9+2M47bGUfV/M9nKiR1qyrMXYnW/md7ew6keNs/ZAFOEyYo7IDJFtdDlKAhtMtMlab37rbUyVbbX7qbjefyA8ZrosT/9HV8evukZMmA6IhjCVbztUwBgYA/MIh5idzp6FSu/IjTsw/C4sx85zMmDHwG9/QQAdV2cbtXExd25Kjz2QNofAY7/IOT7JA4Wc+AmAJGHEZr7OXt3mawZqipa9/JSVb8kKO5tkQsjtJsjfk9HyYZClJ8mYWU9KszSc3vZ2ShSHPcS8tLS1jHuIaCj9PTvu7uIgRc4QR1/Myw7Uqb/s7MStPcTctA4YMqczxAOEAACMqV1NpOtrD3MDzk0ViQ5INgcd4mBGDbuQMCNexhU1UxpzJWdxI0x1dYY4RD3I37Vocbx93MhoqF/A+m5Z95ZWG9ziLM7qi9pRlBVSlcIAr+IxC3Zhkr3AH7TFVZaUBPmY/53LmcWtky5DXuG0NqrTerZSDkBuzlDY1f01NTZvd2RyyPW+lps3ytEluCbOunP0rLZrM57Uko2NAxkm+CCELIdfmUOoxqG1q3s9impSNVGQUKju5hbpiqxcWKN1J/vjidUDlUu6hzrZy9o8MHmWlTeoCzLNIKFQWmZvyDo9wEu0sFVrTuzG2wFVTi9Ihm7p7vzNa4fkB4UKunK2o7RfZgHATZ1Onkh3d9lmaUkpUwn2zHXfTu2m5nXnGU8jK5Ay3NLX6KlzG4tR3WHdkY2Db30yrIxVXgP20U3c/zufyWRa+pldjrDJgx5T/OkDLgW637Et+XLFgLbQscM4sR963FXMz500ZZSF8xQ8UQkPLXsqKW9iFI78NZKOQNSxMmZKVwjMTzsIe9jNcYXpm1l8D+kQWCr/yYXdOW74OVuZ4lZcZkK7b/JT7OMTwuGKjUPhu4/SYw5D7kyxlPGmT2q6X3JP58JdWaBByc77rXjVKm3HaLCX5ICen/PemqX8d5ua8kSQZ5fCk8f4od3XPH9vAn5fncnBZp/ljrpqtNe/b5k8hnMpubuU0AL7lE17iRQ6uuKnTUIGzuZldbGWeMZ/zBJ90j2+Y/bIjl9vtZAdDfmUfn3d9wXhqHZbu3iYOMZ5AbqgtxrJsZ7WhUP+2ZCg0lG7tHPzDa9cp2RGoZrJWrr7ZWpPL9NbXtbL/07dlJJNMMskkM5JJJplkkhnJJJNMMsmMZJJJJplkkhnJJJNMMsmMZJJJJplkRjLJJJNMMiOZZJJJJplkRjLJJJNMMiOZZJJJJpmRTDLJJJPMSCaZZJJJJpmRTDLJJJPMSCaZZJJJZiSTTDLJJJNMAskkk0wyyYxkkkkmmWRGMskkk0wyI5lkkkkmmWRGMskkk0wyI5lkkkkmmZFMMskkk8xIJplkkkkmmZFMMskkk8xIJplkkklmJJNMMskkM5JJJplkkklmVpk/APBoRQWp4YmyAAAAAElFTkSuQmCC"
