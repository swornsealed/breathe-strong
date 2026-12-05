import AVFoundation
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
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "BSAudioRoute") {
      AudioRoute.register(messenger: registrar.messenger())
    }
  }
}

/// After a night the recorder leaves the iPhone in record mode, where sound
/// comes quietly out of the earpiece at the top. Before a clip plays, this
/// puts the phone back to ordinary playback through the loudspeaker. If the
/// phone won't leave record mode, it keeps it and sends the sound to the
/// loudspeaker instead. Answers with where the sound will go.
enum AudioRoute {
  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "breathestrong/audio_route", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      guard call.method == "speaker" else {
        result(FlutterMethodNotImplemented)
        return
      }
      result(AudioRoute.speaker())
    }
  }

  static func speaker() -> String {
    let session = AVAudioSession.sharedInstance()
    // Let go first, so the new mode starts on a fresh route.
    try? session.setActive(false, options: .notifyOthersOnDeactivation)
    do {
      try session.setCategory(.playback, mode: .default, options: [])
    } catch {
      try? session.setCategory(.playAndRecord, mode: .default, options: [.defaultToSpeaker])
    }
    try? session.setActive(true)
    let earpiece = session.currentRoute.outputs.contains { $0.portType == .builtInReceiver }
    if earpiece || session.category == .playAndRecord {
      try? session.overrideOutputAudioPort(.speaker)
    }
    return session.currentRoute.outputs.map { $0.portType.rawValue }.joined(separator: ",")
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
