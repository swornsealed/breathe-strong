import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

// Medium Home Screen plus circular, rectangular and inline Lock Screen widgets.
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
      Mark(onBlue: true).frame(width: 21, height: 21).accessibilityHidden(true)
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
        .frame(maxWidth: 72)
        .accessibilityHidden(true)
        if let rank = state.rank {
          HStack(spacing: 5) {
            Shield().fill(state.rankColor).frame(width: 13, height: 15)
            Text(rank).foregroundColor(Color(red: 0.16, green: 0.2, blue: 0.27))
          }
          .padding(.leading, 6).padding(.trailing, 9).padding(.vertical, 3)
          .background(Capsule().fill(Color.white))
          .layoutPriority(1)
          .accessibilityLabel("Rank, \(rank)")
        } else {
          Text(state.count).foregroundColor(.bsMuted).layoutPriority(1)
        }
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
        Text("Record a night to see your score").foregroundColor(.bsMuted)
      }
      if state.ready && state.rank != nil && state.streak > 0 {
        Spacer(minLength: 2)
        Text(state.runLine).foregroundColor(.bsMuted).layoutPriority(1)
      }
    }
    .font(.system(size: 16))
    .privacySensitive()
    .accessibilityElement(children: .combine)
  }

  var body: some View {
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
          ActionLabel(title: state.ready ? "View sessions" : "Open app", primary: !preferNight)
        }
        Link(destination: Destination.record) {
          ActionLabel(title: recording ? "Open recorder" : "Record tonight",
                      primary: preferNight, night: true)
        }
      }
    }
    .lineLimit(1)
    .minimumScaleFactor(0.82)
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
    .supportedFamilies([.systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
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
