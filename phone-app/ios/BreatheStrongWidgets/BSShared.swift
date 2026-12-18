import Foundation
#if canImport(ActivityKit)
import ActivityKit
#endif

// Shared by the app (Runner) and the widget extension (BreatheStrongWidgets).

enum BSShared {
  /// The App Group both targets belong to. The program's figures are kept here for the widgets.
  static let group = "group.com.breathestrong.app"
  static let key = "widget"
  static var defaults: UserDefaults? { UserDefaults(suiteName: group) }
}

/// Today's figures, written as JSON by the program (index.html, widgetData()) whenever they change.
struct BSWidgetData: Codable {
  struct Item: Codable {
    var t: String
    var k: String
    var d: Bool
  }

  var rank: String?
  var ri: Int?
  var score: Int?
  var next: String?
  var left: Int?
  var hold: Bool?
  var bars: Int?
  var into: Double?
  var done: Int?
  var total: Int?
  var items: [Item]?
  var last: Int?
  var band: String?
  var bandColor: String?
  var nights: [Int?]?
  var missions: Int?
  var week: [Int]?
  var todayIdx: Int?
  var weekNo: Int?
  var weeks: Int?

  static func decode(_ json: String) -> BSWidgetData? {
    guard let data = json.data(using: .utf8) else { return nil }
    return try? JSONDecoder().decode(BSWidgetData.self, from: data)
  }

  static func load() -> BSWidgetData? {
    guard let json = BSShared.defaults?.string(forKey: BSShared.key) else { return nil }
    return decode(json)
  }
}

#if canImport(ActivityKit)
/// The airway routine on the Lock Screen and in the Dynamic Island.
@available(iOS 16.1, *)
struct BSRoutineAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var move: String
    var index: Int
    var total: Int
    var rep: Int
    var reps: Int
    var phase: String
    var paused: Bool
    var endsAt: Date
  }

  var title: String
}

/// The night recording on the Lock Screen, in the Dynamic Island and in StandBy.
@available(iOS 16.1, *)
struct BSRecordAttributes: ActivityAttributes {
  public struct ContentState: Codable, Hashable {
    var note: String
  }

  var start: Date
}
#endif
