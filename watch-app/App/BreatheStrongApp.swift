import SwiftUI

@main
struct BreatheStrongApp: App {
  @StateObject private var engine = Engine()
  @StateObject private var link = PhoneLink.shared

  var body: some Scene {
    WindowGroup {
      RootView()
        .environmentObject(engine)
        .environmentObject(link)
        .environmentObject(engine.health)
        .onAppear {
          if let screen = ProcessInfo.processInfo.environment["BS_SCREEN"] {
            Demo.show(screen, engine: engine, link: link)
          } else {
            link.start()
          }
        }
        .onOpenURL { url in
          // the watch face complication opens the next session not yet done today
          guard url.host == "next", engine.stage == .menu else { return }
          if let k = Kind.allCases.first(where: { !link.done.contains($0.note) }) { engine.begin(k) }
        }
    }
  }
}

/// Fixed screens for the build machine's screenshots. Nothing here runs on a real watch.
enum Demo {
  static func show(_ screen: String, engine: Engine, link: PhoneLink) {
    engine.live = false
    link.run = 12
    link.rank = "Bronze 4"
    link.done = ["routine"]
    engine.health.heart = 61
    switch screen {
    case "intro":
      engine.begin(.airway)
    case "hold":
      engine.begin(.airway)
      engine.startRep()
      engine.rep = 3
      engine.frozen = 3
    case "breathing":
      engine.begin(.breathing)
      engine.breaths = 9
    case "done":
      engine.kind = .breathing
      link.run = 13
      link.sample = true
      engine.health.sample = true
      engine.health.minutes = 8
      engine.health.average = 58
      engine.stage = .done
    case "paused":
      engine.begin(.airway)
      engine.startRep()
      engine.pause()
    case "offer":
      link.offered = .airway
    default:
      break
    }
  }
}

extension Color {
  static let bsBlue = Color(red: 0x3D / 255, green: 0x7F / 255, blue: 0xE6 / 255)
  static let bsLight = Color(red: 0x8F / 255, green: 0xBB / 255, blue: 1)
  static let bsGrey = Color(red: 0xB0 / 255, green: 0xB6 / 255, blue: 0xC1 / 255)
  static let bsDark = Color(red: 0x1C / 255, green: 0x1F / 255, blue: 0x26 / 255)
  static let bsGreen = Color(red: 0x2E / 255, green: 0x9E / 255, blue: 0x5B / 255)
  static let bsHeart = Color(red: 1, green: 0x5A / 255, blue: 0x6E / 255)

  /// The rank's own metal, as the program colours it.
  static func rank(_ name: String?) -> Color {
    let metals: [(String, Color)] = [
      ("Iron", Color(red: 0x8D / 255, green: 0x92 / 255, blue: 0x99 / 255)),
      ("Bronze", Color(red: 0xC9 / 255, green: 0x8A / 255, blue: 0x5B / 255)),
      ("Silver", Color(red: 0xC9 / 255, green: 0xCC / 255, blue: 0xD1 / 255)),
      ("Gold", Color(red: 0xE8 / 255, green: 0xB0 / 255, blue: 0x4B / 255)),
      ("Platinum", Color(red: 0xED / 255, green: 0xEB / 255, blue: 0xE6 / 255)),
      ("Diamond", Color(red: 0x8F / 255, green: 0xD3 / 255, blue: 0xE8 / 255)),
    ]
    guard let name else { return .bsLight }
    return metals.first { name.hasPrefix($0.0) }?.1 ?? .bsLight
  }
}
