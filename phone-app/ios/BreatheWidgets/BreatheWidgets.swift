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
      // 4 am, noon, 6 pm and 8 pm: when the bloke or the wording changes.
      for hour in [4, 12, 18, 20] {
        if let turn = cal.date(bySettingHour: hour, minute: 0, second: 0, of: day),
           turn > now { dates.append(turn) }
      }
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
        BlokeView(pose: BlokePose.pick(state, at: date),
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
        BlokeView(pose: BlokePose.pick(state, at: date),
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
  case ready, thumbs, evening, morning, saved, coffee

  /// Which bloke suits the moment (owner, Dec 2026). Top wins: all done; recording or from
  /// 8 pm; a session done; the morning after a Moderate or Heavy night; morning; otherwise ready.
  static func pick(_ state: BSState, at date: Date) -> BlokePose {
    let cal = Calendar.current
    let hour = cal.component(.hour, from: date)
    if state.complete { return .thumbs }
    if state.recorderStarted != nil || hour >= 20 || hour < 4 { return .evening }
    guard state.ready else { return .ready }
    if state.done > 0 { return .saved }
    if hour < 12 {
      let f = DateFormatter()
      f.calendar = Calendar(identifier: .gregorian)
      f.locale = Locale(identifier: "en_US_POSIX")
      f.dateFormat = "yyyy-MM-dd"
      if let band = state.band, band >= 2, let night = state.night,
         let yesterday = cal.date(byAdding: .day, value: -1, to: date),
         night == f.string(from: yesterday) || night == f.string(from: date) {
        return .coffee
      }
      return .morning
    }
    return .ready
  }

  var pictures: (base: UIImage, lungs: UIImage)? {
    switch self {
    case .ready: return BlokePose.readyPictures
    case .thumbs: return BlokePose.thumbsPictures
    case .evening: return BlokePose.eveningPictures
    case .morning: return BlokePose.morningPictures
    case .saved: return BlokePose.savedPictures
    case .coffee: return BlokePose.coffeePictures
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
  private static let morningPictures = load(blokeMorningPNG, blokeMorningLungsPNG)
  private static let savedPictures = load(blokeSavedPNG, blokeSavedLungsPNG)
  private static let coffeePictures = load(blokeCoffeePNG, blokeCoffeeLungsPNG)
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
private let blokeMorningPNG = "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"
private let blokeMorningLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAAI0AAAEqCAQAAACCORvMAAAFXElEQVR42u3aS2hcVRzH8e+9k8TW1lbRWhEEX23tRhFBaxSF4kJcCF0IikpBUVEXKgiCKxeCLt35WlZ84QtXgnTjSl240EpFWrrwUbVFsWprM3Pvz0Vupk0yU4RMys30+xsCk3nlns/8zzn3nJsimMEpJZBGGmmkkUYaaaSRRhojjTTSSCONNNJII400RhpppJFGGmmkkUYaaYw00kgjjTTSSCONNNJIY6SRRhpppJFGGmmkkcZII4000kgjjTTSSCONkUYaaaSRRhpppJFGGmmMNNJII4000kgjjTTSGGmkkUYaaaSRRhpppDHSSCONNNJII4000kgjjZFGGmmkkUYaaaSRRpqVkEKawelQ0DlN30FWYq0XxKpZ2JUe4WMeJqelW2Wl3CZCHkqSdHN7SGe5/2K5YiqmBqaBI0yw43TU+8rpUAF6wFTzU0szB1MC/zS/rYblH29WTtUUwJHm/llNFUnTp/m3f3YjzYLz36MDnivOVJqSklDQIcDBpmKqhqUkpHnsDKMpCDVTFNQUwD5+Z6KZqUpqwpVsoUO1HO0oW10xYT3P8hnvcCNd4AC/UzQ0BfAie/mGT7iJehkqp7Vnv52QzfkiSS/JP7k1hHyVJHkjhDyXpEqd5Hh2NufLI7y1GebqfJdkJr0cT7I7q0O+TJLsCrk0+xu2bqrUeWDUi4eypV2pYjPvsIUuE3SYosd2poHD/WHgBi6nSweYoAZe4w6qUXarspUwNRt5k6voMtFMzgXwRJ8G4JqTpvUJajq8yiUjHZBb2JmKkHeTzOREqiQ/5rZ8m6SXX/Novk5Sn/SKbpK3Q8rxHWs6Ifcm6c5reJLUqfuP9U66fzLOI6Mbjtu2y1cQ1vE5W6kXdY2akj95nQNczz1MLtonrin5gWl+pBzJuryFG1ZPLehMczWT/JHtTV09uaA7naibF0bVqdo3ylyY35qxZXGzd4V0MhVybo4mA/kO57Lmk8Zq8i6AHWwYOM8UwDomqOg1VxYGvb/L+Tw2mlVV+2gePMVzF7NmwHp8/sUY2MkmektvWZtoOlTcwtZTHNVFrGlQ6iH7NSU9NnDnuJ3ylcDNrGVmSGeB1Uz+r0+5fxR7x22iqYHzTnlMnf5zGdr0AricK1jyJeCyReNMxTncPPSYAvzF8eZezdEhm6AFYS3TS29bm2hgI9uGzpoB9vTXUMf4fuj+cEXBdeNEMze/DOsoFbCHmWYp2eWj/kboIMRzx23yztAjqpnibz5oXhPgQ35icgjOSK43tK9qqoEwFfAyn1NSATUd9vE8NJuhi9v08wh4WrVIuCD7BiwSuukleaX/qtlbGfJMkirdee+oU+ffbFv6SqpNK6jJkMeTzKSbXqqm0XWSQ3lywPbmZMhd2d9wVOmmm156Sd4axSqqbYvL1flwwZr6z7yULSHlgMZ2Qjbm6ezt102d5M2cPQqa9v1X1iT3cTcXMslRfuFT3uMgRTPGDBqdasIqruV2NjHFId5n92iG4fZtZc02az2rOMKxZlgths5Es4NuPfAzxoxmthLmlgGdUywk52MU/avfdXOxdyxpZr/3YlRNHC+a1mwEGGmkkUYaaaSRRhpppDHSSCONNNJII4000khjpJFGGmmkkUYaaaSRRhojjTTSSCONNNJII400RhpppJFGGmmkkUYaaYw00kgjjTTSSCONNNJIY6SRRhpppJFGGmmkkcZII4000kgjjTTSSCONkUYaaaSRRhpppJFGGmkkkEYaaaSRRhpppJFGGiONNNJII4000kgjjTRGGmmkkUYaaaSRRhppjDTSSCONNNJII4000khjpJFGGmmkkUYaacY2/wGrLPlNp0vSqQAAAABJRU5ErkJggg=="
private let blokeSavedPNG = "iVBORw0KGgoAAAANSUhEUgAAAJsAAAEqCAMAAAA1XtLaAAAAkFBMVEVilNgobMvT4/UBUNmPtOOvy+wARscAPLwAAX4Afn5Fe80AS7gA//8AN9YAO7QlY7wAOsQAOsI8gtUCO8Xm7fkA/wBYf9dXhNby+PoAC7MAO78KUMxJeL5JedJOj+SLotytyOzI2PIAAAABU8L8/f0BUb4AS8gASbsAAP8ARsgAVaoAfv4ARscAR8cARsgARsdL45L1AAAAMHRSTlP+/v4N/v6PBQIC/g8BCP7+pPz+bCYBCrukQKRM/0UnFrNPAP7+/vv+Ac8DAlAvsG9fenrZAAAeTElEQVR42sVdiXbbuJIFuEqyHSfpfsvsM2QAcJGo//+7qQJAErtAWXnNPp04tkxdFWq5tQAk3TPX6UP+dbtdr/f7/Xq93kr5jY9T98KLPPNLA/xf3peR49XDxfm4NFfEN53/WmxDd7t//wGwBFxsxQcAl7uE95dhG+YJRPadVFWtr6oihPYMcALK5tZ18zz8BdiGVupV2f3zl30VNQC8SOktV1S86V+LbZ4lLjCAP/4BSPCq6qLQ4OR3QHwS3ZsUcPlF+WVjO7VomPdGGoD4Bhdqm+jphVQSX0EoQ8Ex1vNRGca/Rm7zCYGNEpZgFGX0k/ZgCVLPGKklvOoC/2JMKt64/LF6lt+KbQCZ3RoOltgTgstYyKUsakIFygrQUCW8mlw+EfmFUgriu0+/G9ukkcFK/XcBioXSgcWUa1lTxpQHoUSp3qqBv4o//17Ovxlb2bWN9A4QDK4LJRewgQodBwgHrIH0SsuY6ElhGe+f+LmG34kNPO0Ipoeq07a39n8K23VUdXXR4Bgqngnu//4Nfqv9nXK78+WGwJRi/1kUv9yrJgBLXqB4Jrx/jH+UKsT9BmzDuWxGQDYhsPI/7t//XZukh45KlyKNFIyhWt0e5ffzs6J7hK27Q4ws0U6vC//R0w1ZUVWW+wWjJfQTZddTumGraN8vb09qHXlsCcgsAFjPBdmDAGVCXeBX0CL0D9S1SrOiiqVcu/l3YBvgvxKRMfFZr+vX4+rpGIDvLT2Ku9YFLnOv/Mu9O7+/HBt83gnCQQ9oyCYLrs2SadeGf2uPV2vJKcFur+gbbRADXi/BdgKvewVkbBOaRiYR9esXGoFcZdQ2ilwOw9mOrV+G92FebaJsh69iw3gAqwkoxEXp+0WsyMxrA6Bd8A55x9Y3Z2nqUzlJhDnWQVLrWTYKil7P2nrfPvC1+Q8DG34iMIibovHjcr9+5NDjKLbzAMvZc4Y3riQ0AirFAnh6C5mHGe0YGELVLJs6AL77W/dQ8Uh0Pd8aqWgrw/hFgByheu/vy1LQ+hUarbVxryopTZyD7Xanp7DBei4SGgUXq6WmIqa9ZAlsWkT6t9W/gIiih5bwOPjk+QlsJcT3XjqOin6Td6+EemthI3FUzcOmoBUXXM3NBRYYf9F2y+79MLayu3KpKYSIb/8pl2R7d2HpE1OhgceUkEo0MjxYBKogcPd+LJPLGsLWamgUaS0rVMiWb67C+QYO/iVXCXIYd2nVi0Sl1AG+rN3MDG+5JNMdEjIDhAZCqymnyn0QsaIxNA7yhmoNVDXlIWxSbDWD9Kv2uQuBX7l35yPYJDQO1okcglP5GbXLVcawugZrkWpX7+SLiBQQfK9ypYaMAMDx2zDlY5u6G0ePBvqLnqkwxIZeQ78vd/n3r4sVD0CmIDXpGCtOGXFZgDQNIllAmY0NWMfICX4mXFRNzUxdUgSSegSTmNiATRU1BNZauQ97Rate10/wj/EtTosdbO8ADe5YQTQgSB6rVTHMFds4iaXahgGrnxcUPwEuKbWgmSGZ9cCqpzxsw9t3Asv5TeCKrFkdtQI8QKt8aESY+LUfI0oRuflRip7rkKH+SDgS4q7otasYQMNYtd3N9v4WNGTicBk+efNq6wr2vHLFxvR/ij5NEeJJvDC6/BAYOHddr4Xt6vd3QlOW9UGV3e+vMfSLrF7O8BxmvJXEc8rANndvI1b8vn0ad6+E+baGrlU0xObw+mnJKYzN+LSRfIJ4RorQLF0HbDs4vum1TTSdcCWlXlTS8/aW6dSBzzOWQb5kYhuGaeRAEhwzVGu6MrdVoLWtYqv7W18oqxHSTj/B41gGHZBzeFWJFeIbDtHd9RBFv6cI289qJJpBArfWbvCPSjk+y78FFrXn5XBKYpshIpA64Lx29RWs2KGJCDRmGyyI3b6lB44x3oQ0zsB2/vP75Rf9QX3n5RkCeloh+ofYMKDCovasiIHTvwFObkhgK7s/+l/kRx9hDJZzgHXikXTBESYYReUKzgwN+uOAqU4JbHN3/69/0h8kUIlZwa1GWkV8R4BdCjAK0H5hf+LKpg6gHUv5nrSFGWyhBwXxsWkwa/CJ+rUQXpW6OJoifSbbtACITelrnIHt1JX8W/WL1AGFs+RWHYAWiCYbbVHJmqT2wUU17XS4clHTwKKqG61ksc4SVzhz2C8qelMDQkSOmLF04YyKIiw2dSMuGeGmLH1U7/xvbp+5liIsmC39xc+liR2w2Lew2DQZV/WiWMKXQmaQuEJl066bAxf3HvchkCcIEbAEqfpiTbKYefVu9tzrVwTAbXcmNBi8ANwQwfbR3QHbZ6CWy/u9XiCEsLD5InNSbDfDl0GlDpqUG1Ut30tJcEl5b4ILQUN7E0bU7ZHXxa2B0nDwcuzB1LfvDfm2kV0jg+JGHiM0nTaxMaxO9JCsrn4PiAf2k1w3vC+q+tIzeDDWKWyn5ff/pXxl+lUgmprFGFNsmPFJwrYKQoeoyka3B656reBwn2VOQWxv17LvVcfMDM4mGWTB+LR1Y1YNWlWL9IiOUfVaI6XRMih8pTSzLpOHQFyg6pZmZlSJsEfdoBlKbssNBEepzHIhW7XiVvWjspPaPSU0si4T26CwoaSrIDbLMsVWofewbSiIzp/dNLXQryh8X7MMWynYl5t8gzqYLmwWIATvtwix29/+MdZvVWuD5hc1vrstqic4yx48bKqcVUTlJp2XbgpJqkNrPyPjfnZNrU9caYdQ+EEYVG4O8hCqPgn9lcBmGhz5adZsNilw300SC1stLm4ZZdPg5U3HB2JlgJzqukYNboQEbEHJjf4KX3tNxGfPNrZtUYstQduzoLsWnIXt799ppcMN3RS69gg0Y0UQmqHZnIawGStNvtVm1LGiMKzq2eW9bddomoqhnWmlq/2MQASJu6XY3qpiIdDAVqzJfh1g84tKbExsGO2F5qEYoWpHXY3fDgmuiIT2jcxYFnKhZki0aYMuQhC75MCVTsq6rrCzA4ulhgR3cUphl8KpgVnYitWIKu7XLJby7NeRgF1u3RPTlFymFjJE4fiDfe6hqKSVBDzLKm6Hbqm4audZN85VYVLKTTtVbag2J/NUzveiPQd0VV1Xa5M3jE2ui8sElxlWkTh9BYOfraRGm58gTuJZh0uqNjzOVybHYti2BoGrcTa2u8Qm1tYiMdwWZ8XFYiRCuD2gdOLFUnLzcqNlPvt2KoxSEN07eAjUoFtMBXtKVVdGsKwclewzL/XW3t/vamJDsuTJzSLbBfJDvrZ/CrvUJjmZ2EYas7GBZUgC7/QuHGz3B9j4z8v2xmgYRPQsM1WOYkOb1aZBZPEz8uJxcGqDV86EKTejjkWUxQr2MBFNXPWv6nO/J5EVYxFOGWFRbd/7xr0JBmaStE9h/JilEmhn+VcvpLyJhkfQCsBTee4HfSwsquV7z93ox3WBMxW6YmCVpfPA7S+SjlOZlbIvrqABYWJ+kgvZKrFL+HcfGpEpiXZ1nyLwtiwbm/6i0NaJQ2kOtzJLmQ62klvkW0KTVL8IeP8cbNvPzTpFoXuBa1OqCtwVFI44zfDGrY4WkkEQn6JpRQoB4yF72VdCsRhjpqro+WNsJ8lELFslKP29s2LrbWAQA+dBLpRy373sChwhzDv7VSVg4s5e3HsmvJXaiW66Zikz5Fp6sbjqBbAR4RdZPGxYIHTmPCjY1GdhpaBxDRN9pHuYZs1EeMrryw2cXLlYDFmQSojPwmRbMfWHt2V1uA1mGkag/Vr52AJyA5VrF24RNSK4LTcWMAH5LWE1hwK0yaReTsssBxumEdeFmw16U99IorVgd31DbFNlSUWYwlnofDvV7cDufLuPpo/eVKSgcWx9sH/oY7v4YnPdjLTTG4kM5anRmv2D1ElZ6Ffai1WzByzOZZe2P49gA60r30arGC4nzWLMW+mb6xsK31ZqVIki3i4zsS1v8fm3K7fdDXjUNPN2BVK73hfWvOJ+xm93orfxmCY6mzfMb66j4yJGgcIJdcWdkArgKfc8SB12g5DNRGcaT5AQmuxRRFZyc8Tc7QqZiYDKjWjVC/cTFH2wD4sDNyQxCnrnOwGmkSC0w/cWi9pJysrd/Hkc35fLJX0PYpOzVQOGLyOgUhHgs5ZCxk2ByYk0bAjz2oPGQ0wLlrQlqXHtcty1GOcafKU1Qqs7P2VmjIitAhxunEdyJIJdnnE6h9Z06D5u27iZjg2S1Au/eWV9o4iITXorkDz55kSOuleJmw/Oy+s393Hnrdrzt3lggX1tUhCeajDHIpYqX9cFhL9P25BFjD/LaZZAPMUJlqvaD1Fi/02TVbwviU/S9PZ6WR0TjMmQEgnxrYqiN2fnA3WkXWxbSw5Juib534i1TgG7N2ywdsI7JKISnzML6o1I6JnmZZ5DM43D3I446KLKmsPpven3hEttlejDHKnfB+Mch4MBQchyjzc8GIry62ABCYoN24WqVj2cpmb1wbKzV6DBugPRO4i6AD5+CQQrYWYdBQkUUXYGonuV/rwl5vY/QRnfNzrXcN2VUDHzU/SC+dmujh64n030Rk2eY8kdV3AnR1WEM8jsGlZ0mocQtgmzQArqcV37rMNZSVLVtWrFUb1MnDnxaQtm4qI1a4tpxSVSeVIlU7TROTQ3qLJncBb9ct7mDk64W2ArF4KXYpBAVLFRHzddqlbrro1p7USevbcpHWxnKbYab3Dbp5fa7mNZafflE3zdbrPCdSieqyLKWShlK6qep0qbzGzverOgcuC4qCm4kdJY6XJzdBAYKS4tlzpF9bQpC0Ij2IqtxZZ9G9ttItTBbIvb2D6wWEPruihoP34Ys62D2jpjUHQiIHEVWighqeHgt/RzDL7CGQVZFUzm3XIQborMgkrqQYpaLurV3Cs3yC1Hm9aDtUDiiq0b5d23Ru+6mweH+MGoa7UVCAuyJIlMknpgRu/lEJsFhSyBwooWiO1u7+M7DdveHuWAPymmcxIbJ2rGgcvGBFXqRX7oAAzJPu434w8qiOg9ZnPwx6lxAfH4KbGBznpzhnqPrLF8FGkd9p8L5VyxFKniB5Nj9sp7UHLhgj+qxeKCtudTl8DGN7k13iw1DmwCOm6Ed1R2gr1gzA5ksgKZIJYQ6novdglhYIrMBDF8Q3uw0ZdbX0t9E8H5zBaWWa8s24qkFEuHuhQGsKQOAsvle6g3S2KxeiJuGhxS8+QQ5xmkojUO4l/9iTRY1fLajL7mUFXAlWpHsUvDRah0mSgSAzR3yIw4O2XQjVGCW+X9YeUZT5gYwyptfFfa7D5g7kSNiNxQEsODPQLlsr/45AkthizGKUIzfL6+MbnFYsrYWyG3xnEPGgjxthyZAWW74IKUxWzCNSFoAY6EByM0d3eryNxpNpIPjQVcRthAr11wEJ+Ezi3RYCxFfHOF5itRPBSlsPHx1oV3aQVyGWB28L+7+WjM0S8hRKIV59f89XrOXzjPodWJ6iNw4lITFm0SBvY2ghFE1jMT2yDTVPZA7dc8q2KRMpM/zq2NIHcPVKxokyZdK7YqNH4aVEQZUDgKrfzKmQnTDo3F/dheiqaRhpYrM4gEDw4FII91Lek7zLxSFedpoKLjah8iw1N3pi/t/Z8eurV9GlnJ7SLcscyQ48ATdx4dZ0MenZhw5Zkhat9t6vf+PJd2bbvTw3MUyAOpZUDbPO+6VzXQM7XmUuRRMRknPKTPJXjs1/w5oIuwoHitoBEPn8o6GIMknUc55m+e4LqqepFT8dyc5jamOvKRJbENw9uSjQzTKtU5R7kRM90z6kMSWfaJTiQVDhqeO6ZCCqwN9QqbnKKqzNq8rJ8cklkaW9R7WEcS4PZioUsdVBbBL+vpDxY4ro7jOXQAC4kr2zXWYmZOF3xtxNVyUOuy1qRrY+MnX27vhw8kIsm2THiQwZkq30t+ch8QpaEmZdO1hw+tIVGxLXpSkGV5Dj2hjX+QULWZ34bDZ9aQWDy48yhTdSz0V/zaYmtkN+Iz2OYcp6sH+Gr7jLo60gDh5fCSNT3PGU5Xb9iyOtyQOtv7/Pc+pVv6eRbb3MWdLm8scLbY5NbPwltVVcadjh5+RXIjvI47/Ho3N3o7vTOcFrXHGCq+1pj5dZi+jA0Lq5wFlEt2qkur7+90kYlwsel9f4htOWoNwRxwibHHfnkfLdbvdJGl0ygC4zyYHPJbV34RmxertlE4gOb8zO0iB7DVuhYGK3E/eCynh22ebzzMarG05PzMHQyouD9SsG/mPGoNJMdG9a5EWJSG20ldaLShDsxo6dLUcPoKtjlgozqm4slQvLcCbGi0wRsTEcaeiekL2M5lwOvqfgGoy9IzM4554zvozRIzBfsWomewzSE+uc65yNKDNTdNQjCYO8oQ3Sh5CFswjm6786VIjXNJPGy6D0L9nVlrG/78/JqW0xKZa4blWFuVbNsU5GBbR2Ftz1LYg9inJ7HN8XQUlK0cexMbqp5lCztb4+aGMvMQAqSYT2I7t2OkkrF8tBvu8KJaE/WcbvsAC2uc9pCLI6kYb+7mmj9Gb3h93w6G/Spny4rcFVI47W9+O+BGzH1tw8cYcrlyRT8M3MxOTOXOD+5v5OHYuxf+TvVnsLnatnuLsTzJud/Ibh0Ra/EFGrnjU3b67pHdFRssRHusMpJILw5YKnH6RV6DWxrXNB3rLiSupvt4Yk1x+tMHJzALKY9UbdLXkp/TEIe2MadXITAJmU6vWtJDMXXF9n5afZvVG1OjJED0m5dhux7G1po+Yl9UoYaDzuXyClyK1h/GNryP3J+KRU/enobpNUuaONInha21fZsx6YRLUL7CSpk305OJrRyWkGuDFWilWS2vEZqeIGuPYPMXTYOT00FD9zG+ChsWBrrzEWx+y2rdJIVFs/PLPIiOgN2hWvQwBj+lGqoqXxUU2OrhzvnYTh6n1MYwtpi1tV3Tv/DK9nBEWekSGuFjas5seF3AUmXC3PyerDvG9sEXowQuNWN+XcBaiXk+NjxQKtiIbeQZttOrsS0H1vRsDtxbijGU+b3AbFcC/PKUi23oyvB7jx/S706vM1PFB3MTGtJZqYCT95XRXP8pkR2MqATVLewiuJ6tGV5FkPb0IxfbKbaky1ZjXV6nazLDKfMUjkRdhBGTl75/ZVzIxxbjtMYdXoqN9fnYzM3h9pJuSrH0L40LoMh52BJLOq0twealvpenzjq2sLURD7InufPLclPN98dTNrbwO4/teoMXxgW9CSCbv01LJP+etn7l7bXYluyY1QarqMY0+ct4iJ7e4/k8JPTGzCanr8lON2z53PIa1NjRGuVqXmYI2D26ZWNrIhxryikDP+N6D+QyS4Q3z/ZukNdha7Lz+nAuYMt9kJn14VNWwmMv9p6NJLYbf4xN+ecvY9s2reXKLTyCauvEsLZkvr6o7EA1moTVfGmtD6do+SsW9VBtMBKxrI0rL7OGI1Yaxeb2r18W7/mBViCJ8B9nfmgY3l6T248HmpQkFo6W85TZhjvE3a5HekZLZkVlekHgwkMaTsPXsYH0z/OT05cpIx1esKaeOZy/VE7CIY6eH5sQiWLzHfhXeJwumQ3t8ApsPfM6/18i5/Jc+WMjcIk1NbfuBiv9h/zaIa/7GJvXCQCX97TKYeZ38BnGJJF7ervuvuLk4GYf3UFsqVjkssCvFMz5/Xx4pjElicUd+j1/wcUdH1RNYhvf3bl8/qVIenTeMvV2TmD+WlH62EyNxDaMCa7lDlJ9hSgdf5pnMAdk23GEziddeJ9xLGO0rVAexeav09Y7temzzBoivFydDsrXLyKrcHi+1+8/ytoAx11n73awl9lWeL2u96ZZlnFcluY+RknIMYUL1rgwU7uWrl3hK8NnH66KOZUtBpKIVuYnpiu293NwihH3q07uTPISybV4M7fb9oSyjbilwxPlJDL9yW+n1t1tgR8iuA9ES0Q+FHaIU6nlaDzFnSJNTs4xqSnVx65riHFQfny+dwjdzK/fRb2bbAEP5odYXmMMRMWixRObRwOHeDJjh8ppP5X1+dx06zsP3dRYB3mOgZa6I10W9fgxJsWemz2e5dEl65MdeBN48JGp4u5p4vZaxQoU7NEzRWMzP3jChXxU77jcb6Gnzbbm9l3n8Cy7sCNPIYnZTPsENrVLr4QLxH4KfLrBsGbnqDbXbqJpNn96Lnp9NHQZogsnKztljrrZ0viIGUN+OdWf7x2G0zlSE0gkp55riPO88aN7FlviSnC30d1MF6/W8UPcNx/bEmsl+2fHnGKp4qEyUi628GyNeprZ3XM4c9RNN0cSwUxs6km3QbEFZu3ieezy/v5ybJFOpp6oOGUbTuhxdl9e02mJPKyQL4MXes+xyHCwbvkFdVPNzABjHLp2jNRU7y+X23uUu/GgJGKjOMwrFXwdW2IkKTgYEGu0MxzWeTm2Jl4zGUKvj9GkI9ugSJ66tWO8lzEH9ZNHi6HtS7FNyWAaNrwxVsU/0JfJeVGi0MvDp/ScIkpwrJ+V50OWRE34iPGwZ/YIPOPdVBOiPaYFT+wRSF2JnRWxd0rQveal2CJlXqa8W0TU0b7h+FJ9i3q3hJuPz5Tw7GQr6+ymiLqxRHhsoznDgTmHL3g31ofO/ctQuFdiu/J4zzFaG4oWuZ05hS9hS8ypLm2ie7b0X0xocmxhHuNFmimupc1XPRzJEFvKu01xQ73y45/oILZEEyvV4o6WEg/Nuj/EFuVuqaH1d1nxz2poP40tHkxlGpPMtvlRz3MQWzxqs3RZKBEZMvkledq7Pdq8HD/7Kczjn1rThT9FE4d4OMkcjM7wb7Fg+mBOd33C2vMjLI+wnZPqlvahsS51bnb/CFvChT7y74kNtXntysdnITY8PndzevJj5U1tk0d0POrdHmZMp4TIs/glecQro02s/tFezXOcJuV534fY7vxp/hqfwskrJz3EtiQ87/zIjprcyZNnsA2n8fnJyZTQc7wvedK75dja+UBP4ji2lHd7rDLxPkPehmzSPek+M+oaiVpF1sFh5Mkyb1a/cU7Q0o/HCkeeWBRVHs9ovn/EaVJOOSmJrZ2ukco9y9qQkwzG83R6HtvQdp66sXXmNMuzxwtQ8piqbkofeRnFhr/WXsfAgenrqQyPpz0S1aSeN3iGaTeUw1FsWI28NSMPHQW3Pk4tqwK1RMQmT6WVR6x2UXThcxrVcx9Dh61th/tlZZgRQ90f85Y8ATZ0FuLURR8ZsD7hit/nnLrBfLrFDH17bo86OTcP25xAttGlzDQu2Kx0xyQ4lycOZ2CbuilncjGL8k+RDX3eQ+3Ga/f42RCYuY1Zj+DOADcH9kEGHocgzX4J+GIb2/kdPDnP20/00LMP4YEuFjR9SVVTzyI5dW3DrdMmWGLkEyLq+QEvdZx2H7MLud/NIzbW88TP7RKaCQ1/eAhbyeOCJ3OHpjpBmaVt1i2vmGesOSf6paCt513GVe7dWtHoA7StY9WdbSEk7ijjj/BQ0T7tgEt8UvT+FJcINseb2CpMEgWjJLaH5vC3cX02nHwURAY0bPNEngM1jT3LW9PtmSNxoqQoiBD41Cyx7peJxpnwqhJTbO5TakIPJkVcgtGqSs/Wq74MHnVZEKp+58F+GsF750FF+/wbPmZJ3oQnsElcRD0XOFkdVMfz6JMui4pQ/FXhUAZj4ru/EDw10bohscraTFQ1HmwohFhP7TVQ4YMJyXY4pDzXNcYwB5yL58x4BDbiUwCFvjtIAY8qxCMT5ZmOeGCtdeiUecaafkR6UeNt2HobIafX4fdJVRfumbOxzWAyC7Kw6RPCCbnAvbXYKL0Yd8VTiPvlb76+YRvFfBJnAQirCs+HhL/q2n/MtjwGNJqkIjYuWODR4erm6vIevWsXp4jRfgo+Ij16aWxTvEzsHXX94MITRGPYeu/M4sQlzyKNZzStfHCqoEfA0T6FjediK6RVJZzvpJ8zxCkpsj9tBJuayA48hzxwoSkrd7BM0c6MfPSbdBC9MsNHyCqqhve6gJ0qtrsfIBu7BfoY/rgaZDSelZuoiuidi5pc1MmrlgIThz6D67mEb4OuZcelTxgYkhUuI+2QThvujM+6NOy1ljelW9iwlIS4LIStTpag75CX9CVUhhVuloIedDBmmUiaUVN7yv1SLl1sB2TbPmnDNszqwbrrB+Dc3ELEnSdFcEjLu0eFJHybm3o0HkudHLAxX1yIIA+B72K+zHmCfwBrw1uohPzxQzKGGQJQebsv4Y1RO69Td707ZxMROwheA3UGk8rIOX1ZKZjy+tpqSL28yhn/EHnTe7rk9L/jyO2zrE/qY44j59YmMPXPcWmuN+lrpzl/9Ho4z/ItW7hzs916u8btrqcp+czHrlTIb7frXW8GG+V+sOZ+vd10CGjLow/u6E7tVgUob3Dz7brdpq3W5/3W/wPPyJ4Ei0S7NAAAAABJRU5ErkJggg=="
private let blokeSavedLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAAJsAAAEqCAQAAACoiepjAAAFbklEQVR42u3bTYhVZRzH8e85946ZpCaNGRVF0KQhERFEUYsWJVlEtdCF2M5NOyFoFWTlLiiiVva2CNsU0cZtEUWLFr1gadJCJBDsxUx8GWfuOb8WHq86M3caW8w56Pd3F3dm7uFy7uc+5/k/53/OFMFcekoJZJNNNtmMbLLJJptsRjbZZJNNNiObbLLJJpuRTTbZZJPNyCabbLLJZmSTTTbZZDOyySabbEY22WSTTTYjm2yyySabkU022WSTzcgmm2yyyWZkk0022WQzsskmm2yyGdlkk0022Yxssskmm5FNNtlkk83IJptssslmZJNNNtlkM7LJJptsshnZZJNNNtmMbLLJJptsRjbZZJPNyPb/0u/0V1oSqi7uWpGuohXkomcP0gWi3c0bbCFA4UG6sC+zZj0fMwGM81b3Rlw3R1sP2MgEJwk7WU7dtfHW3UpaEsaAMXrObZcyu519wArZFp7B8IBd1b2i0OXRdu6572hbeCaHP3Vw3dbv3BgrCTXwC1MsmTHXAdSOttkLj1A1y439HGlGWtWMuZqauht1tezUhFGxige4gQElhznWcA2AcBVPsY31VJ0oEOnKowjZnB+THMzDIeT7JHUmMxGyJLuSJKfyYopm6xYfXSHrhbyeJDmT5PesS5E9SeqcybqQrUnOZCp1kndzdYp24brB1gt5O8kggyRTST4LebVhW5t+fkqdKkmV6STvp59em3BdQOuH7EhyJnWSpE6d07k5m5LUmcqarMgg51JnOslrIWV7+9zb0YVCsIFd1PSbqb6gYgmT3Mm9DOgzxk08MSwEBQUVD/Eb39Fra03XdpuyBMb5mgmqi5YWmVEtL/69ouAo93GQXjvd37YXIAU1LzDBYMZ67GyH7TAf8TmnZ50p9AjjfMDS1ha/rc5qZcgdmUrVzGrnUyX5JNeFkMfzxxxbTCV5vpkZr7CS0At5J8l0Mgfb+pB+xkI+nWObKtM5nltStlEaypaLwQRPj9yLHgU1GdESLylYzvZ2DtOy1XkNNjBONWIvrm24RrEWhC2MzyoflzlbRcHWeUb86gWM1jVsJovfxylbHWtruWfYEJqd8QuAGTneHmPpsBN8BbD1gGdYMs9VqWVD3nqe93iS8cWfo9tjq4H7KeaZ0s+/MjbP+gkeuXJKQknNjdw1cg8CHBzifTNyPAXYsvifoy22AriV26jnqZIHhmwfMjVPtVy2+K3yNivpsrML7jkyTcmXHKJo1pZH2E3B9Aj+lYt/3b7dddvcC9maPid4hUnK4Y0zOznE2MiKWS7+HNNeTs2xsAgDSiq28wVl83pFwUGe5S/6DGYcjqFmkuMN8GXPVgP7OEBveOiluWrV5x+28h7lBUA1Pb5iIz/Tp2RA1Zwa1gwo+baF84RWT+O3Nf3aKtXwFH1P1jevzu6WXJOXsn/GKf3erE652A3ytttGz+VI0xKazJ/ZnUeHpHNvT8azKW9mX47mWH7Ny7m+jfZ4u93dkprVPMjtnOQH9nJi+NdRRaTXlIWSlfT4u7lquugfov2meH0RS0n9Hwhl0046Pze30Dpq/5bngrJZn+WSRk1BizfVdPdO8U7Hf+eQTTbZZDOyySabbLIZ2WSTTTbZjGyyySabbEY22WSTTTYjm2yyySabkU022WSTzcgmm2yyGdlkk0022Yxssskmm2xGNtlkk002I5tssskmm5FNNtlkk83IJptssslmZJNNNtlkk0A22WSTzcgmm2yyyWZkk0022WQzsskmm2yyGdlkk0022Yxssskmm2xGNtlkk002I5tssslmZJNNNtlkM7LJJptsshnZZJNNNtmMbLLJJptsRjbZZJNNNiObbLLJJpuRTbZu5l+flzQRcXMJHgAAAABJRU5ErkJggg=="
private let blokeCoffeePNG = "iVBORw0KGgoAAAANSUhEUgAAAKEAAAEqCAMAAABKj8ArAAAAkFBMVEUCTbwMVcUBZd8AWLBhktjT4/QBUcQBVMMAAP6xy+yQtOQAObsAfHxFe84AFn0A/f4BUL0BTL0AO7b2/P0A/wDu9f0WpawAPsP6/f1tc/AAoPZxp+qWoep/f39qnNoAqlVRhNipzfMAPb0AOcM+gs0A/39/AH9IfNBVqqp///+Xu+aaxez/AAAAAAABVMP8/f49iSLyAAAAMHRSTlP99hQM/v6fXwH+/gYC/QMBVqb+DgGgB/5aBQQHFgJKA7WEQrv/BAKmAwKHVAEA/v66KoQcAAAaLUlEQVR42tVdZ4OsKLOmQBFT94STN7zh5qDz///dpQAVsFC07bPn+mH3zEyrTxdUDrDh7HVvb/g/bq8vX77gT9+Hyy928r5OILpKSpgvWf2zHX4VhKo18DSstzcYAQp7aZTtu/oVEGr6cQns6xsb+6IuP5ar/H34rv5yhOo23CvQ8MCgK+umQQI2jfnpHVe/5TNM9fMRagJW7CuDptTgih4X2VxMX3q9m0oIy0lKcKX+AhreBqH3X1F/lE0/GljRNY5SVlyIzn4fLh4k41GE6o9K00kvZ63XtS7NVetVhtGDCCMSVkrkdCmG289EqIYXqC1PfISXxtk7gKPBaP4nq0dJeBTh99/azwaNkS1g5Ewzc7Pel+BAgoP3k/chisFvpUXBZvbAfxf1TMtGr7gGrvcicrV4mKMPIFT6bUIWdilBE4mNHoNAMa877s1/GHj35W6uno4QxXQFIyMvDRfGvplBfhtE60HivB1U91yEeoFFNRrxohe3t1qun1Z5tCwMY2FBarn9HvBXK6t/G/gzEeo1qgARhEpOLyhKGkfF0RDYbEkNURs87X8ZfOq3m969/yKG9nkI+fDllfmr+BHD1NRFgAYkasPS0lC8G1hS07aB6hTELIT3oQWPE0iUDbBZHCIz91K+Ssn19uXi20ejyd9riLx7CsKbXuE1+bQu0TZDjXplkTMz67zhdi3Kz3q17Zdr9B7REI+TkeXoEVFNICactd19uDWNeThJ7RLtnL7v5998lkhTaPQ/tYgftQ5U/Amr/MfwbsyswgnmujAGzeguFNwjFMQu1dJ9RBYChmSsHRnF5Qi73zRCVGh2K9b9Am65DIcEnI6rPn+SGXWOgI+aEvsIcVX+1PDeWG3Jwgh8EzEXjwDBhB80K41iszoEcRdhi6oO935vCQhs3LwmJbj+HBQWImiI4jKEWhdzaV7rALIdgDTqGCI/oF/YrsVv9jprHEAY2RGQqBAjKoKBmO8fsG2AnbTb3DJxPWngfOKFH2YaYqm/Jch8IrLNLSjAMsC/Gi4umbO3Dq0wiyE2lojicYTt8OKvzgxwfORijd2KMtuoZRsAq+mxBiA+mD2IEJ+gvUSUStlSke1TcATDJc0FAHEV9NNqFNy5O5ElmWSmoFGqmgfhYYSWtwujW0B0DyHkGuDsWVoSwiyNH1hkw9t2nXNlIksA5Kjmih43YTmR0C3TgzQ0fKeJmGvPkgiV4vDGmlr7dc5/N1vnCohu22giykzVRyFU9+FV82+JVNQ2l2XkGeHDALU0xOfJT+o0Qr0J9dI26BRpe9Rb5OOs65z+SEUjEVHeqNOrzF8+a+mnDSlwfDwtcpIqExb/d9o1NZe2xBzXzX6MZr5Cmw8PILSupxEM9mo2tp81sNFfqXvmLaVvzJqAzvII/eDmEYStBQjjHIxBhCnqjb75XwAF0D6iWJ7BQPNKO9xPIkRhjfaH/46GXmW9tpF3Mu1XKNYeqw+x/vh7e5aGVljrFfFfTSLUZm2dQkEhXCisl/lbe1br3VBY610zBi8vSQLWaTqhRFm7ft7d7Wn7UL3Lr42WNM0HuXqe2GgIDLVnT7sYMk1EbTm05xBqffe10bK6iMLABewRENE0nnvHpiRBr1mpXBEReHdOYvN/l8VH8QZlxAHRMrNom9Um8hq5n85At9HkOv6i1TnLASMgn7XSbIomucsn3zeILDAGO2aNEf7l8ikQJ7Xe78M7hgqKrV0ecFHTQ5ZKBNwYtSdXM4m4ljY/bhgtWDOBJ3Bq/7fA8i2GwteeMs+GZYS8hpBIMUJYlrgGdsiiYL0ntTNtWLYW2JIUt+XEBguTlMVhiwd8Xs+zYdfyUCMcs0Rx/aC5PcpWnUF4H2AkAsIzCWc5WDzoDmjNynNsB7YiIWdQNGmtP9kTjwNkeRuR0ClvBYFw5lhLwxIedAYMwixXha1YmY/1zK3NtKT1zLOGix4GaK0nyEkNrBG2/YSw7mcLrPGNZ23Vw6PelPUGeAYR16vcFs2bQVh4UsffdQAP45sg5sibtU5R3//DBkvBQ9iz8dKLFWZVciJglI39gshQhcz78fF9N5N/WoCyxxeIM3q5/aP6Wlj3c5Z9FyF0lpghokm1MD50JxCip/fRm+fM5QG5kQbjNbt/9sbI9mwF94Xtl7fJoFMIMaoEtbWXTiDUbjwEvpRnWLrMmvmF/dQphBrjZCyzpqzrIwhrz6eZLIxZUE2/8KzYkwgFWjeL5DcxdlrAQGhZTx62Q9jPksr9XF6FkC/hV8RY0oEl3HCYFC3r2HmZv07pWblskVwhQnUKoYAxpOHK1RttqIZS2TMCz9uqay8l2fi+yimEyiTKxqlapaYQ+r7oZJhNiGbuBTqr7zaBldh8OIVwoiFqd+vaNxsIkWi4IYuPBGsk/Z2TWg/NGwhD987TizN0nrtcFIvVC7F4CU3hJeWcxSip2NcKC7gI5eysJ+sy6pGOIRI2iBxO6eUYISwP9qQiGdtauf5sBdGP0I2vZ2zsFUIrhmtgcRYxQcRwx0IYnQjy5ywvL7WPEMPiTqewILS0t8aTi1wvBSaB5XvSC4gltq1FKccYYGKdy7X1DUaw2zLP6E/VaRry8EFvBenZEVVMNekeaIwwrqMT6NKfo+EiD+eccGwfujrNOIbYHPRfcoQNiVAJGbqNkWfCxsJk/EbwajdNRuKgRXsWoZf79ko0wY//zsE63GQmlYI1X4cdrKysFCNL5XiEjxU1+KGvcpEpDtgJfKPsTsVtpvhXCHARxMbLGuFxnzRT2NAIheIRwLJYZE9tGBua5jAmiFm5PYtQb+DKh1iUvqYw1V1N0vBOuzBNyEpwMsLpqtE4+DUDGAiJzf2DJHRlkl4NDlG4dCciisk6BwdxzjsEX7/cr1BbUXDxJgB6a74K8s2ZtSIaYlhB5VER9+Xh2JKXT8HsMhvXGkUb95VYQUzW23ToCywICz9dUX8cjUFMSThwoQxtirCVNMQgPxYcq8yaJf1dKt9K8Gm41h5s3OCb2QZrnItSa09BrjM+2g9GiDy37ou3g1zWtXgjI/ozjbH5Iyll6jBrhFn98WUta7BGZVU/uVU7J1S1UIj1sMWolkKMlMyzDeQV99LRTVsdEEJk2xWccvKnEhbYdM1l45H2QxewJlODQJX3dUjESAyx7WL7l3GqpU8VEoQuQYlZPte7glGwnqqBcNarSBp+gRxiO8XichLcPYONcpHCL3JubP9PEVZoR9yVsGsMwiAUsY1Qi5yRzY0yfbGzEcN8OO0ma70OkBLXk/EsvL+yvVrniYjGs0xLlDmylXCiFyZqDDUFqZMn3qzyEarboqCbtSNHs2yi+H4W9/onSVvXk3zzZeJexfjsmmJA1lb4pY0rGqO23IJ4CrIcT+jkCg4jHNRdLo9m29V9mo51Gfet9PEN2GLRCZKC3BSKhrJyFyGKqPnJ6LCwnVKBufHDdCitzFbnQokEQMOWgeW437nAPfcZo4n7jQFL4mTlvNi2DDIaolFPPWGvd36o+8Mre2Z9pmUNtBvDSqOYKONaYNrYMWXw95z+FMdhtpj6obxyY25/IdbYGA0u7RyGxHIQ3m+on80CNB/k4uV6UqbNhxTW3fA6AWS8ux9EaHqW3e2FcfNOJiKb2toFHSlnnGbQbHIbjiLEXWy7VEabj2zOdalgbTLdPsOHV5e3BxH9Pbfn0VLRcgGVvMhJ2MLbmChyVsZxW4nCIwj1bWKW3CYId7TsWd9mHG2yZE4/PRlSzO69VcO7dClFDHIBa45xNdjeLtqLF1ObBFGVmI2w+2345hmx2iKsDyBESQKGRDfaynM05IqfQ8jxvm9+GJ2VZjNmLvVb0W/WNSjluokIuzYHIbaaCyGLwu9zNJYOK+os1x6DuGwrlOSUghT5/SneCtxM8zeEPQHMxiDK/eCDiUMVb1rQbMS6Oqv8T9HQzhBJ9nEUX+sSdkJyrjngZSsYJywRiQYvtktAP6i9ZtCxd9laoMrd0aS2VN5rdLxz8x7C9mY76q6rYK/XxLJP4eG0bQq4DwAbAMxC7wULbyZnDOKYPORTpnnjKkx4FnrrxICrxXd2EBYV2eET+030+mWvlOm4gfCu5WgGo4IjZW33JQpzvTUB/RozuGUcM5uWOxPKEvE6pxEqNVTZ6lcjLIwI6sE2TjBUOk4HIQFzov4K83Wr3ZBEKG6f5CGlZroxatd8gu61FZ4geXbXt6L8F7ZlEqZrG+nFZmBjPLBkyuXLcGQahsqW2F0KoHV2NrA7Z8i6U0i/3M5+1elLcN51OTFYTO3BZuWgbfxlYb7Y6zfE4Vo4PCavxfYu+C0QjrdlUArdr9d2co9JbLYv6KVgrO+hh9fX16ri/BNu5hz6CSuHNPm4+PMfXLg5TYNrsWH0JswBqFmi9Co/rAj8+PzbkpNRmWZJi6PN2CTycf5RxcXfNOgugTAudEhV2mKKZCl1N0T8+Dz8L+9EyzPH2ZiZOTjaLJKvZpdYIcA2DN49IhZTmQtbDNVP3/9zOHTNHBnNy3GMJgiEIk7Rp/hlRjjzNhuPDUJQ3OGbxiIFM3OsMuIsZe7mOG+u/tSn4igOQOR2vzOXRl/Ct03Ru/hPta66F9mqxEPolwpxfs8F+N1GrVchvSmsZ2xalg4jZfiXllNCCZ7Z9dsJYRPtyeonIycgXmUeV7LsI1xdWVvRfMQ5jyQRXUo7Rni7ZWxCG4R0COu4yB3DBje1r361jJFuyAuY1lg7zKe0g30K572uVpkPcrdWHlfVFgyDzSWaLmKvDGd/nTtnGVtmYHO80ZtxNjfxhwi9ysMk+aaCOO2dGIRm2oML9k9P3WlImMwSDNOYjNyykeMpYhFCvXlhv91gLiY1CAu30Rf3Hom6pY873nK/FKWfxsSxEKBNGoT7kO/y8VzTaTOdJSKr58LCRbWkmcVEL9BlYigC8abe1jsVsFRWuGh9HSPke2scFfUVmG9cGrv8qKcmYpdKqwsp55Kxhi1l2x+WS5bZVxahv8pC5MhqP9eJ/ymIpshksQ+f1DAsk0D6jVRbSEOeI6u9bkI7WstLMAbRukSkVSxP0gQrMxB6NOQbJGRhUexSLhdMWvUzLUDYX8oDaEIlxq/ORiiy1F0dlRuyoMeVbddnBlWDo2P+LYSBtFFthjaB4GlYkfLWk6XWI5XWWW0j43CxYhvhvA+zSBjWbJZGmiV7nOWPcJ2VikMsc11ezirfc6zCeBfGNIzMiCgibKqgVgnAcQ/hRMPbPglXC4Il0G9FulE8CneJGOFW8wAhbWhhDX2wJvUewqCeBMIsshenguMIU7tQyqBg92MPYR2qn0AoijlQBX7leCZCRVtdELTSrOYPYLY1WvhoGAFXd7/KYgqWoHaD3QYDH6HwRam/16txA2FDSLMoq+wrP6NQLHeUXmdQLsIdEroppeEDTNPiWG4hXJhFtYuTC83eAJIYoUp4yLza4roGiF/GmXkprFDkfrjUOjh5CJlBmOATGfml4bNqwpYgSjttDqUdwleUCxFhW6dYhLR3ApxH5TV+O4wn+ZqPrUE9QqnuFkXsLeGLxR/bQXinhaHEdWFkM0UZVBouzQFUCs0E91cB8doNI9lFaPZhS0aSgHdEF6E2zmsz9jUMEJugRk1P6KyGdbR0aqBqIItTaE6Wd4J9AOg4thuolij/B0rFWy8gk5cF/dWzwyNnLjs0ooFtnaJtXI2Qk2kTKTp5JSK2SiYwWym/hZDNCOndM46XNc8Hed9pmCeLZoolEXZUOA7EdYscTSScZmWyDPuQgZY2tJdcDYN8BgEn05/N7XUbCDE7qGlIB4X58LcLEcY/YXwMw/8SEjO5Fq0ASENiOeVtEPAsNrYFhuaqDFeTs8uxtttKbFIayiErcZvLxiz+WW8tJW5KtG6c1egHss0xEy6yC3JgiUW+klHW6sqlw2ezezojoTfJgNFLWHAaIQ66kuOzIMqlUoB7Cc44nWJycnzo2JqV2SgVvwBhYptIP59xMxmpUCKx+dAJ00/DqOWsBsUf3oYYPCZVQZBERgMXTwTyWhaRdhqh5F/MRxMID6QENvItPcRaD14GcY+COQrTtZURPjaOLTHzyI3zZTKPkmSUKxD2DUSKmS4Z6do5QGuuIHlLIpS39hJWZnXxNYBYfUlEjxXmf+Ywj8IzdpYMOKGV5XCNVmaF77dgpnOn4kHZK6pzELThfgVCdN1niMiY4swZKhTCKuVAHyZi81H2zE9nX4MQRf79GoTFx+d3wR1jDsNVCDF6eo3dwODz+8Sup0/yoRGqqywbPvw+dKJ75MAmCqG4DCFU7w8f2MTEmgP5FUrvQK75MEIccXUVQnkFQiAQ8rv8xRG2wy+EcL2epsWm+oVp+P8AoelHrH7dVWa27Ej8QjSUK4Q4kOQikX2FPCS4FuXhNcwMT0JYYe3lJRsRxBWneVIIW37JRoTcifvbCNfEetXG8F1dsBHhAkYhEeJzL/FU4GVor0AI66gAujP819iGGuE6L20efEXkRg7dcAVCysgW65lapyxsfgXChLM3PC4SJb8NVyDsaJfea/7+CxUKIqRMQTs25VF2llesMVoOVFbPDP9WXDyUUOHqiQhtSdRjEueaNUbbZiAjN8LrRDy3xuISCmqEHaWBnaht1emdeIVGdgipIodp7t95GmZND38A4VSecKyZa72Rh4s4hRJ70tSxqi/yLMB2uAxhS6aXARv7bsNJmV0Nt+E6hJ0i6YT+XnfSjIXzB1bn6mW3Tq6NgZ1gk+5KhHwL4am5DRcycsLGnmR2qhVkOrA6lcaDKxmFzvg4tZ9AyJZp8RRKcxBm93MQJowbVn8WNsv1CuSAEbjE+j+PkI3/Pd/9+2dylC27klXY/ZVEsUFDaG8tF4IL9X14/zs5BOBClZJAOPEyifB1WcJE8yFcinB4TbyjpT0VJO+sMfg7leFHVmmfvA/BxL9Ih5T5BFKkxGTj64HTi0/KQ4avoBCysBA8VUHLhwsRCooIRuZ2A8ShxTiQkPK2xHW2A6OX0oiLO48RmhKYqJEYnmx+UZ6UayJKROiCc2NUUq1fZ8EOt2Aati0d42jAfqFFSUAepVr5pPi1F3Pwj6nwxVnCS3mJOiZoVrlSLy97aSrQcp5ugjzhbBKeZJULEbo607kL2QFMlc/xCOHL88JeM0IzKovNPpTbQgnbC8KKHpVqeriMmdnUimgqFmUl5unKqVr8kAdSPQXyYoTDMnBwbqdM7LCYOMm+jMtiDnNpkxBCCW8JO/rVccAorVW6ixGuC4gGyHlzyhC/TGazNEAi82zshrD2LdGxC1cF5zYm8BClkxZh/E1SrPJshOuOCyMwV1PN1q2Mk9RST0dYrQEykCo2qxI5A3aViZhEuHqxrZNf58F4yga+iFXSvHwDKtiw1hVpb0o8FeFamzGXv4/fm4iQXeZNpRB2iZjNeu1SzPz6ZIQpb57sPYdnelMsl1EIF+DnaOb0RDKZa7KkPVLxRITkpCDDyjx3Q1yVlEqe/SESsUtBIXym3mMpRnlZhV1tY0lHsT08LUOfREgWtTNalSWZ+RpWSdKQDHvRZ6zeEokh/kyEiVYzSValp+oNLsrRZ5uvdmvd8iXTUxGmRt3QFT5pZm6fiLA64AUnEWbPJjuOMJVYFonzMOjc1TXMTE9oVD/kgVhHateOT0SYGuKRkh8JhJewCjtiHKb02FPFDUvoPDhS4yOSia1nIUyzMj/E+hdV912wasn6qyvyewmtBwdpKOg07xXBG3ZMenQpxxCSubdnIOTpRbsdQjheU6mbaRxubvwkM4v7UxAK9Zp4XzrII59YMZ67Zmzj9M1kgdhPRviaTCemrJtrOheI1wm6hKVKEuSnI6S8KO2KpivUuTkm6En9KZnCBmOH6YhgUoLKJ9FQHkWYtL/g9nCxKctMU1iEaS37g1Yq8D/De8u7axEKulIc0wAi+apEeoiNxZ+4zIoLdRnCjXEYPF1XmFIqmN8w3dVaZnbXIORDeso9Hu6Q4GZBVx1PGWtZ4Xh4Lh5HeOPbE09w4IY6pFRmJ9BQ8syOjOYSf6p2u3aUOiCxw9g7jrVXjyBsh4yZtbJbizie2YZhzmDg5xHyvDZCuT6EpaOLx0i2EUeNWrYbq1nVaq5OHhOZx5gYvgFxkIpsL5JKVZNGL+mmzcFyyHi0WmieWIuvya4cDiDOJRuM5ZVGH4PIfJGbjRD8Q/pmWyj7LLZDENmcnDtUYO/bLPdOTpp788Q4du7YA4dQffKOj9gnoV+EaDkMoGDbGP0/SHFTxxA6l9yeR7qHET/lEdFVPBUftZm3nuYzdq6kiflGq5uFn+Dg6RPmEOglUGfvNUeRlxYkQEIQmJn7cLAPjS2LjONomsI/eiPEZq/CHeg5U4HjKZfjPBEYHwHu0/OELHcvzhO0x6AdcFOZ8+7GaZqjOQt2mhU5Pd5A7KfjYhvwQ9rCHiJZB4cv14U5626aXW/OHXF32yGj+WlJtki0YIqePZvBXHheQ+0f+FwG3GyO1ImnKi/T6821msV7oHLNR9h85F1lcFa324f1R+5Vn0MIxxG2fpQHivKZCLuDCINVnjojszGeQWjHmW7MSozPpA5esURs6dNkyCPBD3KKc4TwNIudV5TmrFGbuLiv8vnTIMP07dO0W2gP6xTujhdBuRBy7kcwN3E6zcVXzMEhaEYYomhZDqBwx7YUxXTSKxyJ58yWQ+Vk/3TWShFe7gAWL3SpfBs7HI2MktAT8va++dBooEtO9q0v7k3utbIW3Cw9iE+kxvlnYZgCMb4Q44fdg0LzRt9+P2Fjc+/0ru3DyE05b0wD4wvbaYtUUWB8+yk/Be/DguJpN5Hg3GBCap93ZhwgNz1e4JORuP2kr6dsWMb0kb2yaWWtFcD0w/XThSVXahNN4ZmOI1Asn8Y1fsUqan25U+nEwRAOi+jgqHPHw+4EN2fe4WjC2Vxtd56v8Jiexfzm/Af/sfzx1h6PMP0faPjpkaFos/EAAAAASUVORK5CYII="
private let blokeCoffeeLungsPNG = "iVBORw0KGgoAAAANSUhEUgAAAKEAAAEqCAQAAADXWPiSAAAFTElEQVR42u3ay49kUwDH8e85VWUa8RbCsDELNkOQEYOIV7yCxMLGsBkLESFsycQssLA38QcIS4/EIBEbYkFIJF6RYCEjwYIIY3qq6v4s+k6np7ur0XJn5urvtzadrkp196fvOfeec6sE+29VCSSUUEKTUEIJJTQJJZRQQpNQQgklNAkllFBCk1BCCSU0CSWUUEKTUEIJJTQJJZRQQpNQQgklNAkllFBCk1BCCSU0CSWUUEKTUEIJJTQJJZRQQpNQQgklNAkllFBCk1BCCSU0CSWUUEKTUEIJJTQJJZRQQpNQQgklNAkllFBCk1BCCSU0CSWUUEKTUEIJJTQJJZRQQpNQQgklNAkllFBCk1BCCdfVgMH/gbDkqP1kAlQaj8L1Fu7kuv4DHh3CAgx4mtfYy4OU3s/HOfKPQciOJOMk41zdfqe3j6N1BJxFCFOGnO5AXl8TCoUCTCRc/3y4/CsJ1z0VS/ivjr2y4jujvhMOj+g/K4chhsqv7GtXKoUwlXAtwAYYMAVGLVWA7/mOQtMO59rHgT08QgO44Soe41T28wJvLTkS5ziOcDx3sZmv2Lu48PPSesmjZhjyRH7PQgdyd8jjSeaTvJsTc0reSJI0eT5zKan9urTu+geUlJCnkyQHM8l8km9ydh5KciDJnpBnk4wzTpK8mLmQ0ifCYccDuFLYzZNMqYyAAQ0XcCkHFy+xz2AnDZVKmLCDwgOMF2fHDX9RU5nyAE8yoS7Ofw1hGx/wJ0PgF27l7Pb3KIyYcC+PMu3T1sOwY8AreYaGwZITSKVwLT+ziSmVS9h22PE2oOEJ3uGT/uwkdrflWoGT2ct2pit2pxsOMteezZplz04Z8DZ3MmkvezbwQC407GA7k1W29wtz7OcLppQVz1YabuDGo7iLdIwQFho28+iqEAHe53qu4w6+JMsGbAFGPNajWwIdneqHIbvabdXlNUluCakhDyeZrPKKcW7ry1Zs7egYnHI696z5/pURdcZs1zDkEUY0fdgK64ow3MfWNQkbQjNjw7UC13BRP+bD2tHsAPf87fm0Aa6YeRSfxE0b93RSCVvYssru4FLiha2v89b4N9zBqA+nlNrRe97MOWvMZIcuZcL8zPcoXMLmPgzlrn7BM9qButrRVfiBL9qvRjOGeyGcxuX04N5KF4RTBlw8848PDT/xQ8v06RqDvbJpY86FhbBpjTluSuV1xu1QfoX9MzdZ04+L667OyLP++DEjPmRP+5rCh7xEnXFpU47gnZ1jijBU5tu5bjnrhBEfcTc/Lt4vKezia0ZMVrwa/uCzXmw1dLS4u7ldpjVp0mS6uNB7NecftnArIRe1G//jTBZfP5/kzdR213sDbvzXDPLUsnXvOB9nZ+qKlW8NOT67F++tHOrzXNg+e4w/utkvXDhB3Mv9bKUwYB+f8jLvcYCyytBc2JO5jNu5jS1MqEzYy3N824+7eV1uuTZUzgUG/MJvwMKedFYlr0yBEziThkLDPnrzCdguPyi8FGzQbiysRb70zNyjm/Ldftb60Cr5n3KUJTepelPp/Qer/rdrZAlNQgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZTQJJRQQglNQgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZRQAgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZTQJJRQQglNQgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZTQJJRQQglNQgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZTQJJRQQglNQgkllNAklFBCCU1CCSWU0CSUUEIJTUIJJZTQJJRQwo3WX3QPCfjGqlb8AAAAAElFTkSuQmCC"
