import AVFoundation
import Flutter
import UIKit

// The plugin "takes the job" ReadAlongHostApi: it must have speak() and stop().
// It is also the delegate of the speech engine, so iOS tells it which word is spoken.
public class AiReadAlongPlugin: NSObject, FlutterPlugin, ReadAlongHostApi, AVSpeechSynthesizerDelegate {
  private let synthesizer = AVSpeechSynthesizer()
  // The "phone line" back to Dart (word events go through it).
  private var flutterApi: ReadAlongFlutterApi?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AiReadAlongPlugin()
    // Tell Pigeon: "this object does the work".
    ReadAlongHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    instance.flutterApi = ReadAlongFlutterApi(binaryMessenger: registrar.messenger())
    instance.synthesizer.delegate = instance
  }

  // Dart asks: speak this text.
  func speak(request: SpeakRequest) throws {
    // Let the voice play even when the phone is in silent mode.
    try? AVAudioSession.sharedInstance().setCategory(.playback, mode: .spokenAudio)
    try? AVAudioSession.sharedInstance().setActive(true)

    let utterance = AVSpeechUtterance(string: request.text)
    utterance.voice = AVSpeechSynthesisVoice(language: request.languageTag)
    synthesizer.stopSpeaking(at: .immediate)
    synthesizer.speak(utterance)
  }

  // Dart asks: stop.
  func stop() throws {
    synthesizer.stopSpeaking(at: .immediate)
  }

  // iOS calls this for every word it is about to speak.
  public func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer,
    willSpeakRangeOfSpeechString characterRange: NSRange,
    utterance: AVSpeechUtterance
  ) {
    let start = Int64(characterRange.location)
    let end = Int64(characterRange.location + characterRange.length)
    Task { @MainActor in
      _ = try? await self.flutterApi?.onWordRange(start: start, end: end)
    }
  }

  // iOS calls this when the whole text is finished.
  public func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer,
    didFinish utterance: AVSpeechUtterance
  ) {
    Task { @MainActor in
      _ = try? await self.flutterApi?.onDone()
    }
  }
}
