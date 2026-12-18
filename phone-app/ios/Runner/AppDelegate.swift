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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSLiveBridge") {
      LiveBridge.register(messenger: registrar.messenger())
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
      if call.method == "buzz" {
        // Three buzzes when the room has been measured. Vibration is off
        // while the microphone is in use unless the app asks for it.
        if #available(iOS 13.0, *) {
          try? AVAudioSession.sharedInstance().setAllowHapticsAndSystemSoundsDuringRecording(true)
        }
        for i in 0..<3 {
          DispatchQueue.main.asyncAfter(deadline: .now() + Double(i) * 0.6) {
            AudioServicesPlaySystemSound(kSystemSoundID_Vibrate)
          }
        }
        result(nil)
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
