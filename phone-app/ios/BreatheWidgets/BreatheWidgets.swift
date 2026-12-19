import ActivityKit
import SwiftUI
import UIKit
import WidgetKit

// The Breathe Strong widgets: a round one and a wide one for the lock screen,
// and a medium one for the home screen.
//
// They only show what the app last saved for them in the shared app group
// (lib/widget_data.dart). Nothing is worked out here beyond "is it still the
// same day", and nothing leaves the phone.
//
// The lock screen widgets never use the word "snore": anyone can see a lock
// screen.

let bsGroup = "group.com.breathestrong.app"

// MARK: - What the app saved

struct BSState {
  /// Latest recorded night: the score, its band (0 quiet to 3 heavy), the
  /// evening it started (yyyy-MM-dd) and how far the score has dropped from
  /// the baseline, in percent (only ever a drop).
  var score: Int?
  var band: Int?
  var night: String?
  var drop: Int?

  /// The program, as it was on `day` (yyyy-MM-dd).
  var hasProgram = false
  var day = ""
  var week = 0
  var started = false
  var done = 0
  var of = 4
  var next = ""
  var streak = 0

  static func load() -> BSState {
    var s = BSState()
    let d = UserDefaults(suiteName: bsGroup)
    if let n = json(d?.string(forKey: "night")) {
      s.score = n["score"] as? Int
      s.band = n["band"] as? Int
      s.night = n["night"] as? String
      s.drop = n["drop"] as? Int
    }
    if let p = json(d?.string(forKey: "program")) {
      s.hasProgram = true
      s.day = p["day"] as? String ?? ""
      s.week = p["week"] as? Int ?? 0
      s.started = p["started"] as? Bool ?? false
      s.done = p["done"] as? Int ?? 0
      s.of = p["of"] as? Int ?? 4
      s.next = p["next"] as? String ?? ""
      s.streak = p["streak"] as? Int ?? 0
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

  /// The state as it reads on `date`. The app may not have been opened since
  /// `day`: on a later day nothing is done yet, and the streak only stands if
  /// a session was done on the last day the app saw.
  func on(_ date: Date) -> BSState {
    let today = BSState.dayFormat.string(from: date)
    guard hasProgram, day != today, !day.isEmpty else { return self }
    var s = self
    let yesterday = BSState.dayFormat.string(
      from: Calendar.current.date(byAdding: .day, value: -1, to: date) ?? date)
    if !(day == yesterday && done > 0) { s.streak = 0 }
    s.done = 0
    s.next = ""
    s.day = today
    return s
  }

  /// "Today: 2 of 4 done", without saying what the sessions are.
  var todayLine: String {
    if !hasProgram { return "Open the app to begin" }
    if !started { return "Program not started yet" }
    if done >= of { return "Today: all done" }
    if done == 0 { return "Today: not done yet" }
    return "Today: \(done) of \(of) done"
  }

  var streakLine: String { "Streak: \(streak) day\(streak == 1 ? "" : "s")" }

  /// True once the program is loaded and has begun.
  var ready: Bool { hasProgram && started }

  /// The next session's name, when there is one that suits a lock screen.
  /// The lock screen never says "snore", whatever a session is called.
  var nextName: String? {
    if next.isEmpty || next.lowercased().contains("snor") { return nil }
    return next
  }

  /// The bottom line of the wide lock screen widget.
  var lockLine: String {
    if !ready { return todayLine }
    if done >= of { return streak > 1 ? "All done · \(streak) day streak" : "All done today" }
    if let name = nextName { return "Next: \(name)" }
    return todayLine
  }

  /// The line above the clock.
  var inlineLine: String {
    if !ready { return "Breathe Strong" }
    if done >= of { return "All done today" }
    let count = "\(done) of \(of) done"
    if let name = nextName { return "\(count) · Next: \(name)" }
    return count
  }

  /// "Last night" when the latest recorded night is the one just gone.
  func nightTitle(on date: Date) -> String {
    guard let night = night else { return "NO NIGHT YET" }
    let cal = Calendar.current
    let yesterday = BSState.dayFormat.string(
      from: cal.date(byAdding: .day, value: -1, to: date) ?? date)
    let today = BSState.dayFormat.string(from: date)
    return night == yesterday || night == today ? "LAST NIGHT" : "LATEST NIGHT"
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
    s.score = 12; s.band = 1; s.hasProgram = true; s.started = true
    s.week = 1; s.done = 2; s.streak = 3; s.next = "Airway routine"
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

  /// Now, and again just after midnight, when "today" starts over.
  func getTimeline(in context: Context, completion: @escaping (Timeline<BSEntry>) -> Void) {
    let now = Date()
    let state = BSState.load()
    let cal = Calendar.current
    let midnight = cal.startOfDay(for: cal.date(byAdding: .day, value: 1, to: now) ?? now)
    let entries = [
      BSEntry(date: now, state: state.on(now)),
      BSEntry(date: midnight, state: state.on(midnight)),
    ]
    let again = cal.date(byAdding: .hour, value: 6, to: midnight) ?? midnight
    completion(Timeline(entries: entries, policy: .after(again)))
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

  /// Quiet, light, moderate, heavy: the same colours as the app's score bar.
  static let bsBands: [Color] = [
    Color(red: 0x4C / 255, green: 0xB7 / 255, blue: 0x82 / 255),
    Color(red: 0xF2 / 255, green: 0xCC / 255, blue: 0x4D / 255),
    Color(red: 0xF0 / 255, green: 0x8C / 255, blue: 0x3A / 255),
    Color(red: 0xE5 / 255, green: 0x48 / 255, blue: 0x4D / 255),
  ]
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
/// around the streak in days.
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
        VStack(spacing: -1) {
          Text("\(state.streak)")
            .font(.system(size: 22, weight: .bold, design: .rounded))
            .minimumScaleFactor(0.6)
          Text(state.streak == 1 ? "DAY" : "DAYS")
            .font(.system(size: 8, weight: .bold))
        }
      } else {
        Lungs().frame(width: 22, height: 19)
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(state.ready
      ? "Breathe Strong. \(state.todayLine). \(state.streakLine)"
      : "Breathe Strong")
  }
}

// MARK: - Lock screen, wide

/// Today at a glance: four blocks that fill in as the sessions are done,
/// and what is next.
struct WideView: View {
  let state: BSState

  var body: some View {
    VStack(alignment: .leading, spacing: 4) {
      HStack(alignment: .firstTextBaseline) {
        Text(state.ready && state.week > 0 ? "TODAY · WEEK \(state.week)" : "BREATHE STRONG")
          .font(.system(size: 11, weight: .bold))
          .opacity(0.8)
        Spacer(minLength: 4)
        if state.ready {
          Text("\(min(state.done, state.of)) of \(state.of)")
            .font(.system(size: 13, weight: .bold))
        }
      }
      HStack(spacing: 4) {
        ForEach(0..<4, id: \.self) { i in
          if state.ready && i < state.done {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
              .frame(height: 11)
          } else {
            RoundedRectangle(cornerRadius: 4, style: .continuous)
              .strokeBorder(lineWidth: 1.5)
              .opacity(0.8)
              .frame(height: 11)
          }
        }
      }
      Text(state.lockLine)
        .font(.system(size: 14, weight: .bold))
    }
    .lineLimit(1)
    .minimumScaleFactor(0.75)
    .frame(maxWidth: .infinity, alignment: .leading)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("Breathe Strong. \(state.todayLine). \(state.lockLine)")
  }
}

// MARK: - Lock screen, the line above the clock

struct InlineView: View {
  let state: BSState

  var body: some View {
    Label(state.inlineLine, systemImage: "lungs.fill")
  }
}

// MARK: - Home screen, medium

struct ScoreBar: View {
  let score: Int

  /// Where the score sits along four equal bands (0, 5, 15, 30, 60 and over).
  var position: CGFloat {
    let edges: [CGFloat] = [0, 5, 15, 30, 60]
    let v = CGFloat(min(max(score, 0), 60))
    for i in 0..<4 where v <= edges[i + 1] {
      return (CGFloat(i) + (v - edges[i]) / (edges[i + 1] - edges[i])) / 4
    }
    return 1
  }

  var body: some View {
    GeometryReader { g in
      ZStack(alignment: .leading) {
        Capsule().fill(Color.bsLine).frame(height: 7)
        Capsule().fill(Color.white)
          .frame(width: max(7, position * g.size.width), height: 7)
      }
    }
    .frame(height: 7)
  }
}

struct PillLabel: View {
  let text: String
  let filled: Bool

  var body: some View {
    Text(text)
      .font(.system(size: 14, weight: .bold))
      .lineLimit(1)
      .minimumScaleFactor(0.8)
      .foregroundColor(filled ? .bsLogo : .white)
      .frame(maxWidth: .infinity)
      .frame(height: 36)
      .background(
        ZStack {
          if filled {
            RoundedRectangle(cornerRadius: 11).fill(Color.bsAccent)
          } else {
            RoundedRectangle(cornerRadius: 11).stroke(Color.bsAccentText, lineWidth: 1.5)
          }
        }
      )
  }
}

struct MediumView: View {
  let state: BSState
  let date: Date

  var sessionLine: String {
    if !state.hasProgram { return "Open the app to begin" }
    if !state.started { return "Not started yet" }
    if state.done >= state.of { return "All done today" }
    return "\(state.done) of \(state.of) done"
  }

  var body: some View {
    HStack(spacing: 14) {
      VStack(alignment: .leading, spacing: 5) {
        HStack(spacing: 6) {
          Mark(onBlue: true).frame(width: 18, height: 18)
          Text(state.nightTitle(on: date))
            .font(.system(size: 12, weight: .bold))
            .foregroundColor(.bsAccentText)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
        }
        if let score = state.score {
          HStack(alignment: .firstTextBaseline, spacing: 5) {
            Text("\(score)")
              .font(.system(size: 46, weight: .heavy, design: .rounded))
              .foregroundColor(.bsInk)
            Text("score")
              .font(.system(size: 13, weight: .semibold))
              .foregroundColor(.bsMuted)
          }
          ScoreBar(score: score)
          if let drop = state.drop, drop >= 1 {
            Text("Down \(drop)% since start")
              .font(.system(size: 12, weight: .medium))
              .foregroundColor(.bsMuted)
              .lineLimit(1)
              .minimumScaleFactor(0.8)
          }
        } else {
          Text("Record a night to see your score here.")
            .font(.system(size: 13, weight: .medium))
            .foregroundColor(.bsMuted)
        }
        Spacer(minLength: 0)
      }
      .frame(maxWidth: .infinity, alignment: .leading)

      Rectangle().fill(Color.bsLine).frame(width: 1)

      VStack(alignment: .leading, spacing: 6) {
        VStack(alignment: .leading, spacing: 1) {
          Text(state.week > 0 && state.started ? "Today · Week \(state.week)" : "Today")
            .font(.system(size: 12, weight: .semibold))
            .foregroundColor(.bsMuted)
          Text(sessionLine)
            .font(.system(size: 15, weight: .bold))
            .foregroundColor(.bsInk)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        }
        Spacer(minLength: 0)
        Link(destination: URL(string: "breathestrong://widget/session")!) {
          PillLabel(text: state.done >= state.of && state.started ? "Open sessions" : "Start session",
                    filled: true)
        }
        Link(destination: URL(string: "breathestrong://widget/record")!) {
          PillLabel(text: "Record tonight", filled: false)
        }
      }
      .frame(maxWidth: .infinity, alignment: .leading)
    }
  }
}

// MARK: - The widget

struct BSWidgetView: View {
  @Environment(\.widgetFamily) var family
  let entry: BSEntry

  var body: some View {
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
        .widgetURL(URL(string: "breathestrong://widget/open"))
    }
    .configurationDisplayName("Breathe Strong")
    .description("Your latest night and today's sessions.")
    .supportedFamilies([.systemMedium, .accessoryCircular, .accessoryRectangular, .accessoryInline])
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
    NightActivityWidget()
  }
}
