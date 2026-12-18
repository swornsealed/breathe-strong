import SwiftUI
import WidgetKit

// Home Screen, Lock Screen and StandBy widgets, plus the Live Activities (LiveActivities.swift).
// The figures come from the program through the App Group (BSShared.swift); a tap opens the app.

@main
struct BreatheStrongWidgetBundle: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    RankWidget()
    LastNightWidget()
    WeekWidget()
    RoutineLiveActivity()
    RecordLiveActivity()
  }
}

// MARK: - colours and small parts

enum BS {
  static let blue = Color(red: 0.102, green: 0.337, blue: 0.690)
  static let sky = Color(red: 0.498, green: 0.698, blue: 1.0)
  static let green = Color(red: 0.106, green: 0.498, blue: 0.294)
  static let navy = Color(red: 0.078, green: 0.129, blue: 0.239)
  static let indigo = Color(red: 0.318, green: 0.275, blue: 0.769)
  static let pale = Color(red: 0.788, green: 0.855, blue: 0.957)
  static let metal: [(Color, Color)] = [
    (Color(red: 0.788, green: 0.808, blue: 0.839), Color(red: 0.435, green: 0.459, blue: 0.490)),
    (Color(red: 0.878, green: 0.655, blue: 0.467), Color(red: 0.541, green: 0.353, blue: 0.212)),
    (Color(red: 0.902, green: 0.914, blue: 0.933), Color(red: 0.565, green: 0.592, blue: 0.627)),
    (Color(red: 0.945, green: 0.788, blue: 0.416), Color(red: 0.659, green: 0.471, blue: 0.165)),
    (Color(red: 0.957, green: 0.949, blue: 0.929), Color(red: 0.663, green: 0.651, blue: 0.627)),
    (Color(red: 0.710, green: 0.902, blue: 0.961), Color(red: 0.310, green: 0.616, blue: 0.722)),
  ]

  static func hex(_ s: String?) -> Color? {
    guard var h = s, h.hasPrefix("#"), h.count == 7 else { return nil }
    h.removeFirst()
    guard let v = UInt32(h, radix: 16) else { return nil }
    return Color(red: Double((v >> 16) & 0xFF) / 255, green: Double((v >> 8) & 0xFF) / 255, blue: Double(v & 0xFF) / 255)
  }
}

struct Shield: Shape {
  func path(in r: CGRect) -> Path {
    var p = Path()
    let h = r.height
    p.move(to: CGPoint(x: r.midX, y: r.minY))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + h * 0.14))
    p.addLine(to: CGPoint(x: r.maxX, y: r.minY + h * 0.48))
    p.addQuadCurve(to: CGPoint(x: r.midX, y: r.maxY), control: CGPoint(x: r.maxX, y: r.minY + h * 0.86))
    p.addQuadCurve(to: CGPoint(x: r.minX, y: r.minY + h * 0.48), control: CGPoint(x: r.minX, y: r.minY + h * 0.86))
    p.addLine(to: CGPoint(x: r.minX, y: r.minY + h * 0.14))
    p.closeSubpath()
    return p
  }
}

struct RankShield: View {
  let ri: Int
  let step: String
  var body: some View {
    let m = BS.metal[max(0, min(5, ri))]
    ZStack {
      Shield().fill(LinearGradient(colors: [m.0, m.1], startPoint: .topLeading, endPoint: .bottomTrailing))
      Text(step).font(.system(size: 20, weight: .bold, design: .rounded)).foregroundStyle(Color.black.opacity(0.7))
    }
    .frame(width: 40, height: 45)
  }
}

struct Ring: View {
  let value: Double
  let color: Color
  var width: CGFloat = 8
  var body: some View {
    ZStack {
      Circle().stroke(color.opacity(0.18), lineWidth: width)
      Circle().trim(from: 0, to: max(0.001, min(1, value))).stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round)).rotationEffect(.degrees(-90))
    }
  }
}

struct NightBars: View {
  let nights: [Int?]
  var height: CGFloat = 40
  var body: some View {
    let top = max(21, nights.compactMap { $0 }.max() ?? 21)
    HStack(alignment: .bottom, spacing: 4) {
      ForEach(Array(nights.enumerated()), id: \.offset) { i, v in
        RoundedRectangle(cornerRadius: 3)
          .fill(i == nights.count - 1 ? BS.blue : BS.pale)
          .frame(height: v.map { max(4, height * CGFloat($0) / CGFloat(top)) } ?? 3)
      }
    }
    .frame(height: height, alignment: .bottom)
  }
}

func stepOf(_ rank: String?) -> String { rank?.split(separator: " ").last.map(String.init) ?? "" }

// MARK: - timeline

struct BSEntry: TimelineEntry {
  let date: Date
  let data: BSWidgetData?
}

struct BSProvider: TimelineProvider {
  static let sample = BSWidgetData.decode("""
  {"rank":"Gold 3","ri":3,"score":1860,"next":"Gold 4","left":2,"hold":false,"bars":3,"into":0.33,"done":1,"total":4,
   "items":[{"t":"Breathing trainer","k":"imt","d":true},{"t":"Airway routine","k":"routine","d":false},{"t":"Steady cardio","k":"main","d":false},{"t":"Evening wind-down","k":"evening","d":false}],
   "last":18,"band":"Moderate snoring","bandColor":"#E27A2C","nights":[21,19,17,20,18,20,18],"missions":2,"week":[2,1,0,0,0,0,0],"todayIdx":1,"weekNo":10,"weeks":52}
  """)

  func placeholder(in context: Context) -> BSEntry { BSEntry(date: Date(), data: BSProvider.sample) }

  func getSnapshot(in context: Context, completion: @escaping (BSEntry) -> Void) {
    completion(BSEntry(date: Date(), data: BSWidgetData.load() ?? BSProvider.sample))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<BSEntry>) -> Void) {
    let next = Calendar.current.date(byAdding: .minute, value: 60, to: Date()) ?? Date().addingTimeInterval(3600)
    completion(Timeline(entries: [BSEntry(date: Date(), data: BSWidgetData.load())], policy: .after(next)))
  }
}

struct OpenTheApp: View {
  var body: some View {
    VStack(spacing: 6) {
      Image(systemName: "lungs.fill").font(.title2).foregroundStyle(BS.blue)
      Text("Open Breathe Strong").font(.caption).multilineTextAlignment(.center)
    }
  }
}

// MARK: - Today

struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSToday", provider: BSProvider()) { entry in
      TodayView(data: entry.data).containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Today")
    .description("Today’s sessions and what’s next.")
    .supportedFamilies([.systemSmall, .systemMedium, .accessoryCircular, .accessoryRectangular])
  }
}

struct TodayView: View {
  @Environment(\.widgetFamily) var family
  let data: BSWidgetData?
  var body: some View {
    if let d = data, let total = d.total, total > 0 {
      let done = d.done ?? 0
      switch family {
      case .accessoryCircular:
        Gauge(value: Double(done), in: 0...Double(total)) { Image(systemName: "lungs.fill") } currentValueLabel: { Text("\(done)/\(total)") }
          .gaugeStyle(.accessoryCircular)
      case .accessoryRectangular:
        VStack(alignment: .leading, spacing: 2) {
          Text("Today \(done) of \(total)").font(.headline)
          Text(nextUp(d) ?? "All done").font(.caption)
          if let r = d.rank, let left = d.left, let n = d.next, d.hold != true { Text("\(left) days to \(n) · \(r)").font(.caption2) }
        }
      case .systemMedium:
        HStack(spacing: 14) {
          ringBlock(done: done, total: total).frame(width: 92)
          VStack(alignment: .leading, spacing: 5) {
            ForEach(Array((d.items ?? []).prefix(4).enumerated()), id: \.offset) { _, it in
              HStack(spacing: 8) {
                Image(systemName: it.d ? "checkmark.circle.fill" : "circle").foregroundStyle(it.d ? BS.green : BS.blue)
                Text(it.t).font(.subheadline.weight(.semibold)).foregroundStyle(it.d ? .secondary : .primary).lineLimit(1)
              }
            }
          }
          Spacer(minLength: 0)
        }
      default:
        VStack(alignment: .leading, spacing: 6) {
          ringBlock(done: done, total: total).frame(width: 70, height: 70)
          Spacer(minLength: 0)
          Text(nextUp(d) ?? "All done").font(.subheadline.weight(.semibold)).lineLimit(2)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
      }
    } else {
      OpenTheApp()
    }
  }

  func nextUp(_ d: BSWidgetData) -> String? { d.items?.first(where: { !$0.d }).map { "Next: \($0.t)" } }

  func ringBlock(done: Int, total: Int) -> some View {
    ZStack {
      Ring(value: Double(done) / Double(total), color: BS.blue, width: 9)
      VStack(spacing: 0) {
        Text("\(done)/\(total)").font(.title3.bold())
        Text("today").font(.caption2).foregroundStyle(.secondary)
      }
    }
    .padding(4)
  }
}

// MARK: - Rank

struct RankWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSRank", provider: BSProvider()) { entry in
      RankView(data: entry.data).containerBackground(BS.navy, for: .widget)
    }
    .configurationDisplayName("Your rank")
    .description("Your rank, Score and the days to your next step.")
    .supportedFamilies([.systemSmall, .accessoryInline, .accessoryCircular])
  }
}

struct RankView: View {
  @Environment(\.widgetFamily) var family
  let data: BSWidgetData?
  var body: some View {
    if let d = data, let rank = d.rank {
      let line = d.hold == true ? "Rank on hold" : "\(d.left ?? 0) days to \(d.next ?? "")"
      switch family {
      case .accessoryInline:
        Label(line, systemImage: "shield.fill")
      case .accessoryCircular:
        VStack(spacing: 0) {
          Image(systemName: "shield.fill").font(.caption)
          Text(stepOf(rank)).font(.title3.bold())
          Text(rank.split(separator: " ").first.map(String.init) ?? "").font(.caption2)
        }
      default:
        VStack(alignment: .leading, spacing: 4) {
          HStack(alignment: .top) {
            RankShield(ri: d.ri ?? 0, step: stepOf(rank))
            Spacer()
            if let s = d.score { Text("\(s)").font(.caption.weight(.semibold)).foregroundStyle(.white.opacity(0.75)) }
          }
          Spacer(minLength: 0)
          Text(rank).font(.title3.bold()).foregroundStyle(.white)
          HStack(spacing: 3) {
            ForEach(0..<5, id: \.self) { i in
              let bars = d.bars ?? 0
              let f: Double = i < bars ? 1 : i == bars ? (d.into ?? 0) : 0
              GeometryReader { g in
                ZStack(alignment: .leading) {
                  Capsule().fill(Color.white.opacity(0.18))
                  Capsule().fill(BS.metal[max(0, min(5, d.ri ?? 0))].0).frame(width: g.size.width * f)
                }
              }
              .frame(height: 5)
            }
          }
          Text(line).font(.caption).foregroundStyle(.white.opacity(0.8)).lineLimit(1)
        }
      }
    } else {
      OpenTheApp().foregroundStyle(.white)
    }
  }
}

// MARK: - Last night

struct LastNightWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSLastNight", provider: BSProvider()) { entry in
      LastNightView(data: entry.data).containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("Last night")
    .description("Last night’s snore score and the week before it.")
    .supportedFamilies([.systemSmall, .accessoryCircular])
  }
}

struct LastNightView: View {
  @Environment(\.widgetFamily) var family
  let data: BSWidgetData?
  var body: some View {
    if let d = data, let last = d.last {
      if family == .accessoryCircular {
        VStack(spacing: 0) {
          Image(systemName: "moon.fill").font(.caption)
          Text("\(last)").font(.title2.bold())
        }
      } else {
        VStack(alignment: .leading, spacing: 4) {
          Label("Last night", systemImage: "moon.fill").font(.caption.weight(.semibold)).foregroundStyle(BS.indigo)
          HStack(alignment: .firstTextBaseline, spacing: 6) {
            Text("\(last)").font(.system(size: 34, weight: .bold))
            if let b = d.band { Text(b.replacingOccurrences(of: " snoring", with: "").replacingOccurrences(of: " night", with: "")).font(.caption.weight(.semibold)).foregroundStyle(BS.hex(d.bandColor) ?? .secondary) }
          }
          Spacer(minLength: 0)
          NightBars(nights: d.nights ?? [], height: 34)
        }
      }
    } else {
      OpenTheApp()
    }
  }
}

// MARK: - This week (large)

struct WeekWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "BSWeek", provider: BSProvider()) { entry in
      WeekView(data: entry.data).containerBackground(.fill.tertiary, for: .widget)
    }
    .configurationDisplayName("This week")
    .description("Your week: counted days, seven nights of snore scores and missions.")
    .supportedFamilies([.systemLarge])
  }
}

struct WeekView: View {
  let data: BSWidgetData?
  var body: some View {
    if let d = data {
      VStack(alignment: .leading, spacing: 12) {
        HStack {
          Image(systemName: "lungs.fill").foregroundStyle(BS.blue)
          Text("This week").font(.headline)
          Spacer()
          if let w = d.weekNo, let n = d.weeks { Text("Week \(w) of \(n)").font(.subheadline).foregroundStyle(.secondary) }
        }
        HStack {
          ForEach(0..<7, id: \.self) { i in
            let s = (d.week ?? []).count > i ? d.week![i] : 0
            VStack(spacing: 4) {
              Text(["M", "T", "W", "T", "F", "S", "S"][i]).font(.caption2.weight(.semibold)).foregroundStyle(.secondary)
              ZStack {
                Circle().fill(s == 2 ? BS.green : Color.clear)
                Circle().stroke(i == d.todayIdx ? BS.blue : (s == 2 ? BS.green : Color.secondary.opacity(0.4)), lineWidth: i == d.todayIdx ? 3 : 2)
                if s == 1 { Circle().fill(BS.green).frame(width: 7, height: 7) }
              }
              .frame(width: 28, height: 28)
            }
            .frame(maxWidth: .infinity)
          }
        }
        VStack(alignment: .leading, spacing: 6) {
          HStack {
            Text("Snore score, 7 nights").font(.subheadline.weight(.semibold))
            Spacer()
            let got = (d.nights ?? []).compactMap { $0 }
            if !got.isEmpty { Text("avg \(Int((Double(got.reduce(0, +)) / Double(got.count)).rounded()))").font(.subheadline.bold()).foregroundStyle(BS.green) }
          }
          NightBars(nights: d.nights ?? [], height: 96)
        }
        .padding(12)
        .background(RoundedRectangle(cornerRadius: 16).fill(Color.secondary.opacity(0.1)))
        HStack(spacing: 10) {
          if let r = d.rank { RankShield(ri: d.ri ?? 0, step: stepOf(r)).scaleEffect(0.7).frame(width: 30, height: 34) }
          VStack(alignment: .leading, spacing: 0) {
            if let r = d.rank { Text(r).font(.subheadline.bold()) }
            if let m = d.missions { Text("Missions \(m) of 3").font(.caption).foregroundStyle(.secondary) }
          }
          Spacer()
          if let left = d.left, let n = d.next, d.hold != true { Text("\(left) days to \(n)").font(.caption.weight(.semibold)).foregroundStyle(BS.blue) }
        }
      }
    } else {
      OpenTheApp()
    }
  }
}
