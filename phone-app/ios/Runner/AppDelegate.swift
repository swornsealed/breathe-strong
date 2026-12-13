import Flutter
import SoundAnalysis
import UIKit
import UserNotifications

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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSReminders") {
      Reminders.register(messenger: registrar.messenger())
    }
  }
}

/// Daily reminders, set on the phone itself: nothing goes through a server.
/// The app hands over the reminders for the week ahead and they replace
/// whatever was waiting. Only requests whose id starts "bs-" are touched.
enum Reminders {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/reminders", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      switch call.method {
      case "ask":
        center.requestAuthorization(options: [.alert, .sound]) { granted, _ in
          DispatchQueue.main.async { result(granted) }
        }
      case "set":
        let args = call.arguments as? [String: Any]
        let items = args?["items"] as? [[String: Any]] ?? []
        center.getPendingNotificationRequests { pending in
          let old = pending.map { $0.identifier }.filter { $0.hasPrefix("bs-") }
          center.removePendingNotificationRequests(withIdentifiers: old)
          for item in items {
            guard let id = item["id"] as? String, id.hasPrefix("bs-"),
                  let title = item["title"] as? String,
                  let body = item["body"] as? String,
                  let at = (item["at"] as? NSNumber)?.doubleValue else { continue }
            let date = Date(timeIntervalSince1970: at / 1000)
            if date <= Date() { continue }
            let content = UNMutableNotificationContent()
            content.title = title
            content.body = body
            content.sound = .default
            let parts = Calendar.current.dateComponents([.year, .month, .day, .hour, .minute], from: date)
            let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
            center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger), withCompletionHandler: nil)
          }
          DispatchQueue.main.async { result(true) }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Runs Apple's built-in, on-device sound classifier over saved clips, so the
/// app can suggest what each one was (snoring, a cough, a door). Nothing
/// leaves the phone.
enum SoundLabels {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/sound_labels", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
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
