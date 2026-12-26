import SwiftUI
import WidgetKit

/// What the watch face shows: today's sessions as a ring, and the rank as a shield with the day run in it.
/// Nothing here says what a night sounded like.
struct Today: TimelineEntry {
  let date: Date
  let done: Int
  let run: Int?
  let rank: String?

  static func read() -> Today {
    let d = UserDefaults(suiteName: "group.com.breathestrong.app")
    let f = DateFormatter()
    f.calendar = Calendar(identifier: .gregorian)
    f.locale = Locale(identifier: "en_US_POSIX")
    f.dateFormat = "yyyy-MM-dd"
    let today = d?.string(forKey: "day") == f.string(from: Date())
    return Today(date: Date(), done: today ? min(3, (d?.stringArray(forKey: "done") ?? []).count) : 0,
                 run: d?.object(forKey: "run") as? Int, rank: d?.string(forKey: "rank"))
  }
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Today { Today(date: Date(), done: 2, run: 12, rank: "Bronze 4") }
  func getSnapshot(in context: Context, completion: @escaping (Today) -> Void) {
    completion(context.isPreview ? placeholder(in: context) : Today.read())
  }
  func getTimeline(in context: Context, completion: @escaping (Timeline<Today>) -> Void) {
    // again just after midnight, when the day's ring empties
    let midnight = Calendar.current.startOfDay(for: Date().addingTimeInterval(86400)).addingTimeInterval(60)
    completion(Timeline(entries: [Today.read()], policy: .after(midnight)))
  }
}

struct RingView: View {
  let entry: Today
  var body: some View {
    Gauge(value: Double(entry.done), in: 0...3) {
      Text("OF 3")
    } currentValueLabel: {
      Text("\(entry.done)").font(.system(size: 22, weight: .heavy, design: .rounded))
    }
    .gaugeStyle(.accessoryCircularCapacity)
    .tint(Color(red: 0x3D / 255, green: 0x7F / 255, blue: 0xE6 / 255))
    .widgetURL(URL(string: "breathestrong://next"))
    .accessibilityLabel("Breathe Strong. \(entry.done) of 3 sessions done today")
    .containerBackground(.clear, for: .widget)
  }
}

/// The rank badge's outline: a plain shield.
struct Shield: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    p.move(to: CGPoint(x: r.midX, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.16))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * 0.5))
    p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.minY + r.height * 0.86))
    p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.5), control: CGPoint(x: r.minX, y: r.minY + r.height * 0.86))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * 0.16))
    p.closeSubpath()
    return p
  }
}

struct RankView: View {
  let entry: Today
  private var colour: Color {
    let metals: [(String, Color)] = [
      ("Iron", Color(red: 0x8D / 255, green: 0x92 / 255, blue: 0x99 / 255)),
      ("Bronze", Color(red: 0xC9 / 255, green: 0x8A / 255, blue: 0x5B / 255)),
      ("Silver", Color(red: 0xC9 / 255, green: 0xCC / 255, blue: 0xD1 / 255)),
      ("Gold", Color(red: 0xE8 / 255, green: 0xB0 / 255, blue: 0x4B / 255)),
      ("Platinum", Color(red: 0xED / 255, green: 0xEB / 255, blue: 0xE6 / 255)),
      ("Diamond", Color(red: 0x8F / 255, green: 0xD3 / 255, blue: 0xE8 / 255)),
    ]
    guard let rank = entry.rank else { return Color(red: 0x3D / 255, green: 0x7F / 255, blue: 0xE6 / 255) }
    return metals.first { rank.hasPrefix($0.0) }?.1 ?? .white
  }
  var body: some View {
    ZStack {
      AccessoryWidgetBackground()
      Shield().fill(colour).padding(7)
      Text(entry.run.map { "\($0)" } ?? "–")
        .font(.system(size: 17, weight: .heavy, design: .rounded))
        .foregroundStyle(.black.opacity(0.8))
        .minimumScaleFactor(0.6)
        .offset(y: -2)
    }
    .widgetURL(URL(string: "breathestrong://next"))
    .accessibilityLabel(entry.rank.map { "Breathe Strong. Rank, \($0)" } ?? "Breathe Strong. \(entry.run ?? 0) day run")
    .containerBackground(.clear, for: .widget)
  }
}

struct TodayRing: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSTodayRing", provider: Provider()) { RingView(entry: $0) }
      .configurationDisplayName("Today")
      .description("How many of today's sessions are done.")
      .supportedFamilies([.accessoryCircular])
  }
}

struct RankBadge: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSRank", provider: Provider()) { RankView(entry: $0) }
      .configurationDisplayName("Rank")
      .description("Your rank and day run.")
      .supportedFamilies([.accessoryCircular])
  }
}

@main
struct BreatheStrongComplications: WidgetBundle {
  var body: some Widget {
    TodayRing()
    RankBadge()
  }
}
