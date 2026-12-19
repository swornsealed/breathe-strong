import AVFoundation
import AudioToolbox
import Flutter
import SoundAnalysis
import UIKit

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

/// Runs Apple's built-in, on-device sound classifier over saved clips, so the
/// app can suggest what each one was (snoring, a cough, a door). Nothing
/// leaves the phone.
enum SoundLabels {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/sound_labels", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      if call.method == "buzz" {
        // Three buzzes when the room has been measured. Vibration is off
        // while the microphone is in use unless the app asks for it.
        // It is allowed when recording is set up; this is a second ask, and
        // what the phone answers is kept with the night.
        var how = "ok"
        let session = AVAudioSession.sharedInstance()
        if #available(iOS 13.0, *), !session.allowHapticsAndSystemSoundsDuringRecording {
          do {
            try session.setAllowHapticsAndSystemSoundsDuringRecording(true)
          } catch {
            how = "vibration not allowed: \(error.localizedDescription)"
          }
        }
        if UIApplication.shared.applicationState != .active { how += " (app not on screen)" }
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
