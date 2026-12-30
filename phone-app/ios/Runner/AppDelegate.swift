import AVFoundation
import ActivityKit
import AudioToolbox
import CoreHaptics
import Flutter
import SoundAnalysis
import UIKit
import UserNotifications
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSSoundLabels") {
      SoundLabels.register(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSGarmin") {
      GarminChannel.register(messenger: registrar.messenger())
      registrar.addSceneDelegate(GarminChannel.links)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSWidgetBridge") {
      WidgetBridge.shared.register(registrar: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSNightActivity") {
      NightActivityChannel.register(messenger: registrar.messenger())
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSRemind") {
      RemindChannel.shared.register(messenger: registrar.messenger())
    }
  }
}

/// "Remind me" in the program: one notification on this phone for the next
/// session. Flutter says "schedule" with how many seconds from now, a title
/// and a line of text, or "cancel". There is only ever one: asking again
/// replaces it. The first use asks for permission to show notifications.
final class RemindChannel: NSObject, UNUserNotificationCenterDelegate {
  static let shared = RemindChannel()
  static let identifier = "bs-remind"
  static let micIdentifier = "bs-mic"

  func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/remind", binaryMessenger: messenger)
    // No plugin in this app uses notifications, so this is the only delegate.
    UNUserNotificationCenter.current().delegate = self
    channel.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "cancel":
        center.removePendingNotificationRequests(withIdentifiers: [RemindChannel.identifier])
        result("ok")
      case "schedule":
        guard let args = call.arguments as? [String: Any],
          let seconds = (args["seconds"] as? NSNumber)?.doubleValue, seconds >= 1,
          let title = args["title"] as? String, !title.isEmpty
        else {
          result("failed")
          return
        }
        let body = args["body"] as? String ?? ""
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
          guard granted else {
            DispatchQueue.main.async { result("denied") }
            return
          }
          let content = UNMutableNotificationContent()
          content.title = title
          content.body = body
          content.sound = UNNotificationSound.default
          let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
          let request = UNNotificationRequest(
            identifier: RemindChannel.identifier, content: content, trigger: trigger)
          center.removePendingNotificationRequests(withIdentifiers: [RemindChannel.identifier])
          center.add(request) { error in
            DispatchQueue.main.async { result(error == nil ? "ok" : "failed") }
          }
        }
      // A night being recorded has lost the microphone. "allow" asks for
      // permission while the app is on screen; "micLost" has the phone say
      // so in a few seconds (it still arrives if the app is put to sleep);
      // "micBack" takes that back.
      case "allow":
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async { result(granted ? "ok" : "denied") }
        }
      case "micLost":
        guard let args = call.arguments as? [String: Any],
          let seconds = (args["seconds"] as? NSNumber)?.doubleValue, seconds >= 1,
          let title = args["title"] as? String, !title.isEmpty
        else {
          result("failed")
          return
        }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = args["body"] as? String ?? ""
        content.sound = UNNotificationSound.default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: seconds, repeats: false)
        let request = UNNotificationRequest(
          identifier: RemindChannel.micIdentifier, content: content, trigger: trigger)
        center.add(request) { error in
          DispatchQueue.main.async { result(error == nil ? "ok" : "failed") }
        }
      case "micBack":
        center.removePendingNotificationRequests(withIdentifiers: [RemindChannel.micIdentifier])
        center.removeDeliveredNotifications(withIdentifiers: [RemindChannel.micIdentifier])
        result("ok")
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Shows the reminder even when the app is open on screen.
  func userNotificationCenter(
    _ center: UNUserNotificationCenter,
    willPresent notification: UNNotification,
    withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
  ) {
    if #available(iOS 14.0, *) {
      completionHandler([.banner, .sound])
    } else {
      completionHandler([.alert, .sound])
    }
  }
}

/// What the lock screen card shows while a night is being recorded. The same
/// few lines are in the widgets (ios/BreatheWidgets), which draw the card;
/// the two must stay identical.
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

/// The lock screen card for a night in progress (a Live Activity). Flutter
/// says "show" each time the night moves to a new stage, "end" when the
/// night is stopped, and "clear" when the app opens with no night running.
/// Nothing about what was heard is ever put on the card.
enum NightActivityChannel {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/night_activity", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard #available(iOS 16.2, *) else {
        result("unsupported")
        return
      }
      let args = call.arguments as? [String: Any] ?? [:]
      func date(_ key: String) -> Date? {
        guard let ms = args[key] as? NSNumber else { return nil }
        return Date(timeIntervalSince1970: ms.doubleValue / 1000)
      }
      switch call.method {
      case "show":
        guard let phase = args["phase"] as? String, let started = date("started") else {
          result("bad")
          return
        }
        NightActivityCard.show(phase: phase, started: started, until: date("until"), result: result)
      case "end":
        guard let started = date("started"), let ended = date("ended") else {
          result("bad")
          return
        }
        NightActivityCard.end(started: started, ended: ended, result: result)
      case "clear":
        NightActivityCard.clear(result: result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

@available(iOS 16.2, *)
enum NightActivityCard {
  private static var live: Activity<NightActivityAttributes>? {
    Activity<NightActivityAttributes>.activities.first {
      $0.activityState == .active || $0.activityState == .stale
    }
  }

  static func show(phase: String, started: Date, until: Date?, result: @escaping FlutterResult) {
    let state = NightActivityAttributes.ContentState(phase: phase, started: started, until: until, ended: nil)
    // iPhone stops keeping a card up to date after about eight hours. A
    // little before that the card stops showing a running time.
    let content = ActivityContent(state: state, staleDate: started.addingTimeInterval(7.75 * 3600))
    if let activity = live {
      Task { @MainActor in
        await activity.update(content)
        result("updated")
      }
      return
    }
    guard ActivityAuthorizationInfo().areActivitiesEnabled else {
      result("off")
      return
    }
    do {
      _ = try Activity<NightActivityAttributes>.request(
        attributes: NightActivityAttributes(), content: content, pushType: nil)
      result("started")
    } catch {
      result("failed: \(error.localizedDescription)")
    }
  }

  static func end(started: Date, ended: Date, result: @escaping FlutterResult) {
    let state = NightActivityAttributes.ContentState(phase: "done", started: started, until: nil, ended: ended)
    let content = ActivityContent(state: state, staleDate: nil)
    Task { @MainActor in
      for activity in Activity<NightActivityAttributes>.activities {
        await activity.end(content, dismissalPolicy: .default)
      }
      result("ended")
    }
  }

  /// Takes the card off the lock screen: one that no night stands behind any
  /// more (the app was closed while it was showing), or the finished one once
  /// the owner has tapped it or opened the app.
  static func clear(result: @escaping FlutterResult) {
    Task { @MainActor in
      // Every card, the finished "Night recorded" one included: a card that
      // has ended still sits on the lock screen until it is dismissed.
      for activity in Activity<NightActivityAttributes>.activities {
        await activity.end(nil, dismissalPolicy: .immediate)
      }
      result("cleared")
    }
  }
}

/// The Garmin watch, as the Flutter side sees it: "known" (has a watch been
/// chosen on this phone), "choose" (open Garmin Connect to choose one) and
/// "open" (ask the watch to open the Breathe Strong watch app). When Garmin
/// Connect hands a chosen watch back, Flutter is told with "chosen".
enum GarminChannel {
  private static var channel: FlutterMethodChannel?
  static let links = GarminLinks()

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/garmin", binaryMessenger: messenger)
    GarminChannel.channel = channel
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "known":
        result(GarminWatch.shared().hasWatch())
      case "choose":
        GarminWatch.shared().chooseWatch()
        result(nil)
      case "open":
        GarminWatch.shared().openApp(done: { answer in result(answer) })
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  static func chosen(_ count: Int) {
    channel?.invokeMethod("chosen", arguments: count)
  }
}

/// Garmin Connect hands the chosen watch back through a link to this app.
/// Any other link (Google sign-in) is left for Flutter's plugins.
final class GarminLinks: NSObject, FlutterSceneLifeCycleDelegate {
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    for context in URLContexts where context.url.scheme == GarminWatch.urlScheme {
      GarminChannel.chosen(GarminWatch.shared().handle(url: context.url))
      return true
    }
    return false
  }
}

/// The link between the app and its lock screen and home screen widgets
/// (ios/BreatheWidgets). The app saves what the widgets show into the shared
/// app group and asks them to redraw; a tap on a widget arrives here as a
/// breathestrong://widget/... link and is passed on to the app.
final class WidgetBridge: NSObject, FlutterSceneLifeCycleDelegate {
  static let shared = WidgetBridge()
  static let group = "group.com.breathestrong.app"

  private var channel: FlutterMethodChannel?

  /// A tap that arrived before the app was ready to hear about it.
  private var pending: String?

  func register(registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "breathestrong/widget", binaryMessenger: registrar.messenger())
    self.channel = channel
    registrar.addSceneDelegate(self)
    channel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "save":
        guard let values = call.arguments as? [String: String],
              let store = UserDefaults(suiteName: WidgetBridge.group) else {
          result(false)
          return
        }
        for (key, value) in values { store.set(value, forKey: key) }
        WidgetCenter.shared.reloadAllTimelines()
        result(true)
      case "pending":
        result(self?.pending)
        self?.pending = nil
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// "record", "session" or "open" from a widget link, or nil for any other link.
  private func action(_ url: URL?) -> String? {
    guard let url = url, url.scheme == "breathestrong", url.host == "widget" else { return nil }
    return url.lastPathComponent
  }

  /// The app was opened by a tap on a widget.
  @objc(scene:willConnectToSession:options:)
  func scene(
    _ scene: UIScene,
    willConnectTo session: UISceneSession,
    options connectionOptions: UIScene.ConnectionOptions?
  ) -> Bool {
    if let options = connectionOptions {
      for context in options.urlContexts {
        if let a = action(context.url) { pending = a }
      }
    }
    return false
  }

  /// A widget was tapped while the app was already running.
  @objc(scene:openURLContexts:)
  func scene(_ scene: UIScene, openURLContexts URLContexts: Set<UIOpenURLContext>) -> Bool {
    var handled = false
    for context in URLContexts {
      if let a = action(context.url) {
        pending = a
        handled = true
      }
    }
    if handled { channel?.invokeMethod("tapped", arguments: nil) }
    return handled
  }
}

/// Runs Apple's built-in, on-device sound classifier over saved clips, so the
/// app can suggest what each one was (snoring, a cough, a door). Nothing
/// leaves the phone.
enum SoundLabels {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/sound_labels", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "handBack" {
        // Recording a night and playing a clip leave the audio session set
        // up as for a call. Left like that, the tones in the program's
        // pages went silent until the app was restarted. Put it back to the
        // ordinary kind the pages use: it mixes with other apps' sound and
        // follows the ring switch.
        let session = AVAudioSession.sharedInstance()
        var how = "ok"
        do { try session.setActive(false, options: .notifyOthersOnDeactivation) } catch { how = "still in use: \(error.localizedDescription)" }
        do {
          try session.setCategory(.ambient, mode: .default, options: [])
          try session.setActive(true)
        } catch { how = "not handed back: \(error.localizedDescription)" }
        result(how)
        return
      }
      if call.method == "buzz" {
        // Three buzzes when the room has been measured. Vibration is off
        // while the microphone is in use unless the app asks for it.
        // It is allowed when recording is set up; this is a second ask, and
        // what the phone answers is kept with the night.
        //
        // The plain vibration did not reach the owner's phone on three
        // nights, so the buzz now goes two ways at once: the plain vibration,
        // and a pattern through the phone's haptic engine tied to the
        // recording's own audio session. Each answer is kept with the night.
        var how = "ok"
        let session = AVAudioSession.sharedInstance()
        if !session.allowHapticsAndSystemSoundsDuringRecording {
          do {
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
            how += "; allowed late"
          } catch {
            how = "vibration not allowed: \(error.localizedDescription)"
          }
        }
        if UIApplication.shared.applicationState != .active { how += " (app not on screen)" }
        how += "; " + SoundLabels.hapticBuzz(session: session)
        for i in 0..<3 {
          DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
          }
        }
        result(how)
        return
      }
      guard call.method == "classify",
            let args = call.arguments as? [String: Any],
            let paths = args["paths"] as? [String] else {
        result(FlutterMethodNotImplemented)
        return
      }
      DispatchQueue.global(qos: .userInitiated).async {
        var out: [String: [String: Double]] = [:]
        for path in paths {
          if let scores = SoundLabels.classify(path: path) { out[path] = scores }
        }
        DispatchQueue.main.async { result(out) }
      }
    }
  }

  /// Kept while a buzz plays: the engine stops if nothing holds on to it.
  private static var hapticEngine: CHHapticEngine?

  /// Three strong half-second buzzes through the haptic engine. Returns what
  /// happened, in a few words.
  static func hapticBuzz(session: AVAudioSession) -> String {
    guard CHHapticEngine.capabilitiesForHardware().supportsHaptics else { return "no haptic engine" }
    do {
      let engine = try CHHapticEngine(audioSession: session)
      engine.playsHapticsOnly = true
      engine.isAutoShutdownEnabled = false
      try engine.start()
      let strong = CHHapticEventParameter(parameterID: .hapticIntensity, value: 1.0)
      let dull = CHHapticEventParameter(parameterID: .hapticSharpness, value: 0.4)
      let events = (0..<3).map { i in
        CHHapticEvent(eventType: .hapticContinuous, parameters: [strong, dull],
                      relativeTime: Double(i) * 0.6, duration: 0.45)
      }
      let player = try engine.makePlayer(with: try CHHapticPattern(events: events, parameters: []))
      try player.start(atTime: CHHapticTimeImmediate)
      hapticEngine = engine
      DispatchQueue.main.asyncAfter(deadline: .now() + 3.0) {
        hapticEngine?.stop(completionHandler: nil)
        hapticEngine = nil
      }
      return "pattern played"
    } catch {
      return "pattern failed: \(error.localizedDescription)"
    }
  }

  /// Each sound the classifier knows, with the most confident it was of that
  /// sound anywhere in the clip. Sounds below 5% are left out.
  static func classify(path: String) -> [String: Double]? {
    do {
      let analyzer = try SNAudioFileAnalyzer(url: URL(fileURLWithPath: path))
      let request = try SNClassifySoundRequest(classifierIdentifier: .version1)
      request.overlapFactor = 0.5
      let observer = Observer()
      try analyzer.add(request, withObserver: observer)
      analyzer.analyze()
      return observer.best.filter { $0.value >= 0.05 }
    } catch {
      return nil
    }
  }

  final class Observer: NSObject, SNResultsObserving {
    var best: [String: Double] = [:]

    func request(_ request: SNRequest, didProduce result: SNResult) {
      guard let r = result as? SNClassificationResult else { return }
      for c in r.classifications {
        best[c.identifier] = max(best[c.identifier] ?? 0, c.confidence)
      }
    }
  }
}
