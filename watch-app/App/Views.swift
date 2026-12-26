import SwiftUI
import WatchKit

/// Every size on these screens was drawn for the 46 mm watch (208 points wide). On any other watch, from the
/// 40 mm to the Ultra, sizes are scaled by the screen's width so each screen still fits without scrolling.
let screenScale: CGFloat = min(1.06, max(0.74, WKInterfaceDevice.current().screenBounds.width / 208))
func z(_ v: CGFloat) -> CGFloat { (v * screenScale).rounded() }

struct RootView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var link: PhoneLink

  var body: some View {
    NavigationStack {
      screen
    }
  }

  private var screen: some View {
    ZStack {
      Color.black.ignoresSafeArea()
      if let offer = link.offered, engine.stage == .menu {
        OfferView(kind: offer)
      } else if engine.paused {
        PausedView()
      } else {
        switch engine.stage {
        case .menu: StartView()
        case .intro: IntroView()
        case .work, .rest, .swap, .setRest: HoldView()
        case .count: BreathingView()
        case .done: DoneView()
        }
      }
    }
  }
}

// MARK: Start

struct StartView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var link: PhoneLink

  var body: some View {
    ScrollView {
      VStack(spacing: 6) {
        HStack(alignment: .center) {
          VStack(alignment: .leading, spacing: 0) {
            if let run = link.run {
              HStack(alignment: .firstTextBaseline, spacing: 4) {
                Text("\(run)").font(.system(size: z(34), weight: .heavy, design: .rounded))
                Text("day run").font(.system(size: z(15), weight: .semibold)).foregroundStyle(Color.bsGrey)
              }
            } else {
              Text("Breathe Strong").font(.system(size: z(17), weight: .heavy)).foregroundStyle(Color.bsLight)
            }
            if let rank = link.rank {
              Text(rank).font(.system(size: z(15), weight: .bold)).foregroundStyle(Color.rank(rank))
            } else if link.run == nil {
              Text("Open the iPhone app to link").font(.system(size: z(13))).foregroundStyle(Color.bsGrey)
            }
          }
          Spacer(minLength: 0)
          CliffView(lungs: Color.rank(link.rank)).frame(height: z(78))
        }
        .padding(.horizontal, 6)
        ForEach(Kind.allCases) { kind in
          SessionButton(kind: kind, done: link.done.contains(kind.note), next: kind == next)
        }
      }
    }
  }

  /// The first session not yet done today.
  private var next: Kind? { Kind.allCases.first { !link.done.contains($0.note) } }
}

struct SessionButton: View {
  @EnvironmentObject var engine: Engine
  let kind: Kind
  let done: Bool
  let next: Bool

  var body: some View {
    Button { engine.begin(kind) } label: {
      HStack(spacing: 10) {
        if done {
          Image(systemName: "checkmark").font(.system(size: z(18), weight: .heavy)).foregroundStyle(Color.bsGreen)
        }
        VStack(alignment: .leading, spacing: 0) {
          Text(kind.title).font(.system(size: z(21), weight: .heavy))
          Text(done ? "Done today" : next ? "\(kind.time) · next up" : kind.time)
            .font(.system(size: z(14), weight: .semibold))
            .foregroundStyle(done ? Color.bsGrey : Color.white.opacity(0.9))
        }
        Spacer(minLength: 0)
      }
      .padding(.horizontal, 16)
      .frame(maxWidth: .infinity, minHeight: z(56))
      .background(RoundedRectangle(cornerRadius: z(20), style: .continuous).fill(next ? Color.bsBlue : Color.bsDark))
      .overlay(RoundedRectangle(cornerRadius: z(20), style: .continuous).stroke(Color.bsBlue, lineWidth: next ? 0 : 1.5))
    }
    .buttonStyle(.plain)
  }
}

/// The bloke, with a second picture of just his lungs so they can take the rank's colour and fill with a breath.
struct CliffView: View {
  var lungs: Color = .white
  var fill: CGFloat = 1

  var body: some View {
    Image("Cliff").resizable().scaledToFit()
      .overlay(
        Image("CliffLungs").resizable().renderingMode(.template).scaledToFit()
          .foregroundStyle(lungs)
          .opacity(0.35 + 0.65 * fill)
      )
      .accessibilityHidden(true)
  }
}

// MARK: Next move

struct IntroView: View {
  @EnvironmentObject var engine: Engine

  var body: some View {
    VStack(spacing: 2) {
      Text("\(engine.mi + 1) OF \(engine.moves.count)").font(.system(size: z(15), weight: .heavy)).foregroundStyle(Color.bsLight)
      Text(engine.move.name).font(.system(size: z(27), weight: .heavy)).multilineTextAlignment(.center)
        .lineLimit(2).minimumScaleFactor(0.7)
      Text(engine.move.cue).font(.system(size: z(16), weight: .medium)).foregroundStyle(Color.bsGrey)
        .lineLimit(1).minimumScaleFactor(0.7)
      Spacer(minLength: 4)
      BigButton(title: "Start") { engine.startRep() }
    }
    .padding(.horizontal, 8)
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button { engine.close() } label: { Image(systemName: "xmark") }
      }
    }
  }
}

struct BigButton: View {
  let title: String
  var filled = true
  var compact = false
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title).font(.system(size: z(compact ? 18 : 21), weight: .heavy))
        .frame(maxWidth: .infinity, minHeight: z(compact ? 40 : 50))
        .background(Capsule().fill(filled ? Color.bsBlue : Color.bsDark))
        .overlay(Capsule().stroke(Color.bsBlue, lineWidth: filled ? 0 : 1.5))
    }
    .buttonStyle(.plain)
  }
}

// MARK: Hold and rest

struct HoldView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var health: Health

  private var working: Bool { engine.stage == .work }
  private var word: String {
    switch engine.stage {
    case .work: return engine.move.word
    case .swap: return "SWAP SIDES"
    default: return "REST"
    }
  }
  private var line: String {
    switch engine.stage {
    case .setRest: return "Set \(engine.breaths / Sessions.breathsPerSet + 1) of \(Sessions.sets) next"
    case .swap: return "Other cheek"
    default: return engine.move.reps > 1 ? "\(engine.move.name) · \(engine.rep + 1) of \(engine.move.reps)" : engine.move.cue
    }
  }

  var body: some View {
    TimelineView(.animation(minimumInterval: 1.0 / 20)) { _ in
      ZStack {
        EdgeRing(left: CGFloat(engine.left / max(0.1, engine.total)), colour: working ? .bsBlue : Color(white: 0.42))
        VStack(spacing: 0) {
          Text(word).font(.system(size: z(18), weight: .heavy)).foregroundStyle(working || engine.stage == .swap ? Color.bsLight : Color.bsGrey)
          Text(engine.clock)
            .font(.system(size: z(engine.seconds >= 60 ? 58 : 84), weight: .heavy, design: .rounded))
            .monospacedDigit()
            .foregroundStyle(working ? Color.white : Color.bsGrey)
            .minimumScaleFactor(0.6).lineLimit(1)
            .padding(.vertical, z(-8))
          Text(line).font(.system(size: z(15), weight: .semibold)).foregroundStyle(Color.bsGrey)
            .lineLimit(1).minimumScaleFactor(0.6)
          HStack(spacing: 8) {
            if let heart = health.heart {
              HStack(spacing: 3) {
                Image(systemName: "heart.fill").font(.system(size: z(13)))
                Text("\(heart)").font(.system(size: z(17), weight: .heavy)).monospacedDigit()
              }
              .foregroundStyle(Color.bsHeart)
              .accessibilityLabel("Heart rate \(heart)")
            }
            SmallButton(title: "Pause") { engine.pause() }
            if health.heart == nil { SmallButton(title: "Skip") { engine.skip() } }
          }
          .padding(.top, 6)
        }
        .padding(.horizontal, 22)
        .padding(.top, 6)
      }
      .ignoresSafeArea()
    }
  }
}

struct SmallButton: View {
  let title: String
  let action: () -> Void

  var body: some View {
    Button(action: action) {
      Text(title).font(.system(size: z(16), weight: .bold))
        .padding(.horizontal, 16).frame(minHeight: z(38))
        .background(Capsule().fill(Color.bsDark))
        .overlay(Capsule().stroke(Color(white: 0.3), lineWidth: 1.5))
    }
    .buttonStyle(.plain)
  }
}

/// The countdown ring, run round the very edge of the watch's screen.
struct EdgeRing: View {
  let left: CGFloat
  let colour: Color

  var body: some View {
    GeometryReader { g in
      let r = min(g.size.width, g.size.height) * 0.24
      let shape = RoundedRectangle(cornerRadius: r, style: .continuous)
      ZStack {
        shape.stroke(Color(white: 0.11), lineWidth: 8)
        shape.trim(from: 0, to: max(0, min(1, left)))
          .stroke(colour, style: StrokeStyle(lineWidth: 8, lineCap: .round))
      }
      .padding(5)
    }
  }
}

struct PausedView: View {
  @EnvironmentObject var engine: Engine

  var body: some View {
    VStack(spacing: 8) {
      Text("PAUSED").font(.system(size: z(20), weight: .heavy)).foregroundStyle(Color.bsLight)
      Spacer(minLength: 0)
      BigButton(title: "Resume", compact: true) { engine.resume() }
      if engine.stage != .count { BigButton(title: "Skip this move", filled: false, compact: true) { engine.paused = false; engine.skip() } }
      BigButton(title: "End", filled: false, compact: true) { engine.close() }
    }
    .padding(.horizontal, 8)
  }
}

// MARK: Breathing trainer

struct BreathingView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var health: Health
  @EnvironmentObject var link: PhoneLink

  var body: some View {
    // The trainer's breath is sharp in and easy out; the picture keeps a steady pace to follow:
    // two and a half seconds filling, two and a half emptying.
    TimelineView(.animation(minimumInterval: 1.0 / 24)) { t in
      let at = t.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5)
      let rising = at < 2.5
      let fill = CGFloat(0.5 - 0.5 * cos(at / 5 * 2 * .pi))
      Button { engine.breath() } label: {
        VStack(spacing: 0) {
          ZStack {
            Circle()
              .fill(RadialGradient(colors: [Color(red: 0.86, green: 0.91, blue: 1), .bsBlue], center: .center, startRadius: 4, endRadius: z(70)))
              .scaleEffect(0.78 + 0.22 * fill)
            CliffView(lungs: Color.rank(link.rank), fill: fill)
              .padding(10)
              .scaleEffect(0.92 + 0.08 * fill)
          }
          .frame(maxHeight: .infinity)
          Text(rising ? "Breathe in" : "Breathe out").font(.system(size: z(20), weight: .heavy))
          Text("Breath \(engine.breaths % Sessions.breathsPerSet + 1) of \(Sessions.breathsPerSet) · Set \(engine.breaths / Sessions.breathsPerSet + 1) of \(Sessions.sets)")
            .font(.system(size: z(14), weight: .semibold)).foregroundStyle(Color.bsGrey)
            .lineLimit(1).minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
      }
      .buttonStyle(.plain)
      .pinchToPress()
      .accessibilityLabel("Count a breath")
    }
    .overlay(alignment: .topLeading) {
      if let heart = health.heart {
        HStack(spacing: 3) {
          Image(systemName: "heart.fill").font(.system(size: z(11)))
          Text("\(heart)").font(.system(size: z(15), weight: .heavy)).monospacedDigit()
        }
        .foregroundStyle(Color.bsHeart)
        .padding(.leading, 10)
      }
    }
    .toolbar {
      ToolbarItem(placement: .cancellationAction) {
        Button { engine.pause() } label: { Image(systemName: "pause.fill") }
      }
    }
  }
}

extension View {
  /// On watches that have the pinch (double tap) gesture, a pinch presses this button.
  @ViewBuilder func pinchToPress() -> some View {
    if #available(watchOS 11.0, *) {
      self.handGestureShortcut(.primaryAction)
    } else {
      self
    }
  }
}

// MARK: Done

struct DoneView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var health: Health
  @EnvironmentObject var link: PhoneLink
  @State private var glow = false

  var body: some View {
    ZStack {
      RadialGradient(colors: [Color(red: 0.88, green: 0.64, blue: 0.36).opacity(glow ? 0.5 : 0), .clear],
                     center: UnitPoint(x: 0.5, y: 0.3), startRadius: 0, endRadius: z(150))
        .ignoresSafeArea()
      VStack(spacing: 1) {
        Image("CliffDone").resizable().scaledToFit().frame(minHeight: z(50), maxHeight: .infinity).accessibilityHidden(true)
        Text(title).font(.system(size: z(25), weight: .heavy)).lineLimit(1).minimumScaleFactor(0.7)
        Text(line).font(.system(size: z(14), weight: .semibold)).foregroundStyle(Color.bsGrey)
          .lineLimit(1).minimumScaleFactor(0.7)
        if !engine.skipped, health.minutes > 0, health.saves {
          HStack(spacing: 8) {
            Label("\(health.minutes) mindful min", systemImage: "heart.fill").labelStyle(.titleAndIcon)
            if let avg = health.average { Text("\(avg) avg").foregroundStyle(Color.bsLight) }
          }
          .font(.system(size: z(13), weight: .bold))
          .padding(.top, 2)
        }
        BigButton(title: "Close", filled: false, compact: true) { engine.close() }.padding(.top, 3)
      }
      .padding(.horizontal, 8)
    }
    .onAppear { withAnimation(.easeOut(duration: 0.9)) { glow = !engine.skipped } }
  }

  private var title: String {
    if engine.skipped { return "Done" }
    if let run = link.run { return "\(run) day run" }
    return "Done"
  }

  private var line: String {
    if engine.skipped { return "Not counted: a move was skipped" }
    return link.linked ? "Sent to your iPhone" : "Tick it off in the app"
  }
}

// MARK: Started on the iPhone

struct OfferView: View {
  @EnvironmentObject var engine: Engine
  @EnvironmentObject var link: PhoneLink
  let kind: Kind

  var body: some View {
    VStack(spacing: 6) {
      VStack(alignment: .leading, spacing: 1) {
        Text("BREATHE STRONG").font(.system(size: z(13), weight: .heavy)).foregroundStyle(Color.bsLight)
        Text(kind == .airway ? "Airway routine" : kind.title).font(.system(size: z(22), weight: .heavy))
          .lineLimit(1).minimumScaleFactor(0.6)
        Text("Started on your iPhone").font(.system(size: z(14), weight: .semibold)).foregroundStyle(Color.bsGrey)
          .lineLimit(1).minimumScaleFactor(0.6)
      }
      .frame(maxWidth: .infinity, alignment: .leading)
      .padding(.horizontal, 12).padding(.vertical, 8)
      .background(RoundedRectangle(cornerRadius: z(18), style: .continuous).fill(Color.bsDark))
      Spacer(minLength: 0)
      BigButton(title: "Do it here", compact: true) {
        link.offered = nil
        engine.begin(kind)
      }
      BigButton(title: "Not now", filled: false, compact: true) { link.offered = nil }
    }
    .padding(.horizontal, 8)
  }
}
