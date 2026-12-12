import Flutter
import SoundAnalysis
import UIKit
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSWidgetBridge") {
      WidgetBridge.shared.register(registrar: registrar)
    }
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
