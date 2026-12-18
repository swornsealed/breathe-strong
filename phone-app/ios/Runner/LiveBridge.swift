import Flutter
import Foundation
import WidgetKit
#if canImport(ActivityKit)
import ActivityKit
#endif

/// Takes what the program wants shown outside the app (lib/live_bridge.dart) and hands it to iOS:
/// the widgets' figures go to the App Group, the routine and the night recording become Live Activities,
/// which iOS shows on the Lock Screen, in the Dynamic Island and in StandBy.
enum LiveBridge {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/live", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let args = call.arguments as? [String: Any] ?? [:]
      switch call.method {
      case "widget":
        if let json = args["json"] as? String {
          BSShared.defaults?.set(json, forKey: BSShared.key)
          WidgetCenter.shared.reloadAllTimelines()
        }
      case "routine":
        if #available(iOS 16.2, *) { RoutineActivity.update(args) }
      case "routineEnd":
        if #available(iOS 16.2, *) { RoutineActivity.end() }
      case "recordStart":
        if #available(iOS 16.2, *) { RecordActivity.start(args) }
      case "recordEnd":
        if #available(iOS 16.2, *) { RecordActivity.end() }
      default:
        result(FlutterMethodNotImplemented)
        return
      }
      result(nil)
    }
  }

  static func number(_ v: Any?) -> Double? {
    if let n = v as? NSNumber { return n.doubleValue }
    return nil
  }
}

#if canImport(ActivityKit)
@available(iOS 16.2, *)
enum RoutineActivity {
  static func state(_ a: [String: Any]) -> BSRoutineAttributes.ContentState {
    let ends = LiveBridge.number(a["endsAt"]).map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date().addingTimeInterval(600)
    return BSRoutineAttributes.ContentState(
      move: a["move"] as? String ?? "Airway routine",
      index: Int(LiveBridge.number(a["index"]) ?? 1),
      total: Int(LiveBridge.number(a["total"]) ?? 1),
      rep: Int(LiveBridge.number(a["rep"]) ?? 1),
      reps: Int(LiveBridge.number(a["reps"]) ?? 1),
      phase: a["phase"] as? String ?? "",
      paused: (a["paused"] as? NSNumber)?.boolValue ?? false,
      endsAt: ends)
  }

  static func update(_ a: [String: Any]) {
    let s = state(a)
    let content = ActivityContent(state: s, staleDate: s.endsAt.addingTimeInterval(900))
    if let activity = Activity<BSRoutineAttributes>.activities.first {
      Task { await activity.update(content) }
      return
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let title = a["title"] as? String ?? "Airway routine"
    _ = try? Activity<BSRoutineAttributes>.request(attributes: BSRoutineAttributes(title: title), content: content, pushType: nil)
  }

  static func end() {
    for activity in Activity<BSRoutineAttributes>.activities {
      Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
  }
}

@available(iOS 16.2, *)
enum RecordActivity {
  static func start(_ a: [String: Any]) {
    end()
    guard ActivityAuthorizationInfo().areActivitiesEnabled else { return }
    let start = LiveBridge.number(a["start"]).map { Date(timeIntervalSince1970: $0 / 1000) } ?? Date()
    let content = ActivityContent(state: BSRecordAttributes.ContentState(note: "Phone face down"), staleDate: start.addingTimeInterval(16 * 3600))
    _ = try? Activity<BSRecordAttributes>.request(attributes: BSRecordAttributes(start: start), content: content, pushType: nil)
  }

  static func end() {
    for activity in Activity<BSRecordAttributes>.activities {
      Task { await activity.end(nil, dismissalPolicy: .immediate) }
    }
  }
}
#endif
