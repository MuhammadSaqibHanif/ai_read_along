import AVFoundation
import Flutter
import UIKit

// A text to speak that also carries the request id,
// so every event can say which text it belongs to.
final class TaggedUtterance: AVSpeechUtterance {
  var id: Int64 = 0
}

// The plugin "takes the job" ReadAlongHostApi: it does what Dart asks.
// It is also the delegate of the speech engine, so iOS tells it which word is spoken.
public class AiReadAlongPlugin: NSObject, FlutterPlugin, ReadAlongHostApi, AVSpeechSynthesizerDelegate {
  private let synthesizer = AVSpeechSynthesizer()
  // The first time, iOS can need seconds to load a voice. On the main thread the
  // screen would freeze. So the slow work waits here, one job after another.
  private let queue = DispatchQueue(label: "ai_read_along", qos: .userInitiated)
  private lazy var sound = SoundSession(queue: queue)
  // The "phone line" back to Dart (word events go through it).
  private var flutterApi: ReadAlongFlutterApi?

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = AiReadAlongPlugin()
    // Tell Pigeon: "this object does the work".
    ReadAlongHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: instance)
    instance.flutterApi = ReadAlongFlutterApi(binaryMessenger: registrar.messenger())
    instance.synthesizer.delegate = instance
    instance.sound.onLost = { [weak instance] in instance?.flutterApi?.onAudioLost { _ in } }
    instance.sound.onBack = { [weak instance] in instance?.flutterApi?.onAudioBack { _ in } }
    // Only after "publish" does Flutter call detachFromEngine.
    registrar.publish(instance)
  }

  // Flutter closes, but the app can go on without it. Then nobody could stop the voice.
  public func detachFromEngine(for registrar: FlutterPluginRegistrar) {
    flutterApi = nil
    queue.async {
      self.synthesizer.stopSpeaking(at: .immediate)
      self.sound.giveBack()
    }
  }

  // Does the job on the queue, and sends the answer to Dart on the main thread.
  private func answer<T>(
    _ completion: @escaping (Result<T, Error>) -> Void, _ job: @escaping () throws -> T
  ) {
    queue.async {
      let result = Result { try job() }
      DispatchQueue.main.async { completion(result) }
    }
  }

  // Dart asks: speak this text.
  func speak(request: SpeakRequest, completion: @escaping (Result<Void, Error>) -> Void) {
    answer(completion) { try self.speak(request) }
  }

  private func speak(_ request: SpeakRequest) throws {
    // The voice that the app has chosen, or else the normal voice of this language.
    let chosen = request.voiceId.flatMap { AVSpeechSynthesisVoice(identifier: $0) }
    // Without this check, iOS stays silent and tells nobody.
    guard let voice = chosen ?? AVSpeechSynthesisVoice(language: request.languageTag) else {
      throw PigeonError(
        code: "language-not-supported",
        message: "Cannot speak \(request.languageTag)",
        details: nil)
    }
    guard sound.take(request.audioMode) else {
      throw PigeonError(code: "audio-busy", message: "Another app has the sound", details: nil)
    }

    let utterance = TaggedUtterance(string: request.text)
    utterance.id = request.utteranceId
    utterance.voice = voice
    utterance.rate = rate(for: request.speed)
    utterance.pitchMultiplier = Float(request.pitch)
    utterance.volume = Float(request.volume)
    synthesizer.stopSpeaking(at: .immediate)
    synthesizer.speak(utterance)
  }

  // Dart sends 1.0 for the normal speed. iOS has its own numbers from 0 to 1,
  // and Apple does not say how fast they are. So we measured them with
  // example/integration_test/speed_test.dart (iOS 27 simulator, en-US voice).
  // Other voices can be a little different.
  private static let rates: [(speed: Double, rate: Double)] = [
    (0.59, 0.05),  // almost the slowest that iOS can do
    (0.76, 0.25),
    (0.91, 0.375),
    (1.00, 0.5),
    (1.72, 0.625),
    (2.48, 0.75),
  ]

  // Finds the two nearest speeds in the list and takes the place between them.
  private func rate(for speed: Double) -> Float {
    let rates = AiReadAlongPlugin.rates
    guard let next = rates.firstIndex(where: { $0.speed >= speed }) else {
      return Float(rates[rates.count - 1].rate)
    }
    if next == 0 { return Float(rates[0].rate) }
    let low = rates[next - 1]
    let high = rates[next]
    let part = (speed - low.speed) / (high.speed - low.speed)
    return Float(low.rate + part * (high.rate - low.rate))
  }

  // Dart asks: is there a voice for this language?
  func isLanguageAvailable(
    languageTag: String, completion: @escaping (Result<Bool, Error>) -> Void
  ) {
    answer(completion) { AVSpeechSynthesisVoice(language: languageTag) != nil }
  }

  // iOS shows only the voices that are on the phone, so nothing "needs a download".
  func voiceStatus(
    languageTag: String, completion: @escaping (Result<VoiceStatus, Error>) -> Void
  ) {
    answer(completion) {
      AVSpeechSynthesisVoice(language: languageTag) == nil ? .notSupported : .ready
    }
  }

  func voices(completion: @escaping (Result<[VoiceData], Error>) -> Void) {
    answer(completion) {
      AVSpeechSynthesisVoice.speechVoices().map { voice in
        VoiceData(
          id: voice.identifier,
          name: voice.name,
          languageTag: voice.language,
          // iOS: 1 = default, 2 = enhanced, 3 = premium. Android: 300, 400, 500.
          quality: Int64(200 + voice.quality.rawValue * 100),
          needsInternet: false,
          isInstalled: true,
          gender: self.gender(of: voice))
      }
    }
  }

  private func gender(of voice: AVSpeechSynthesisVoice) -> VoiceGender? {
    guard #available(iOS 13.0, *) else { return nil }
    switch voice.gender {
    case .male: return .male
    case .female: return .female
    default: return nil
    }
  }

  // Apple does not let an app open the voice settings.
  func openVoiceDownload(completion: @escaping (Result<Bool, Error>) -> Void) {
    completion(.success(false))
  }

  // iOS has no fixed limit. We use the Android number, so both phones cut the same way.
  func maxInputLength() throws -> Int64 {
    return 4000
  }

  // Dart asks: stop.
  func stop() throws {
    queue.async { self.synthesizer.stopSpeaking(at: .immediate) }
  }

  // Dart says: the reading has ended.
  func releaseAudio() throws {
    queue.async { self.sound.release() }
  }

  // Sends one event to Dart, on the main thread.
  private func send(
    _ utterance: AVSpeechUtterance, _ event: @escaping (ReadAlongFlutterApi, Int64) -> Void
  ) {
    guard let id = (utterance as? TaggedUtterance)?.id else { return }
    DispatchQueue.main.async {
      if let api = self.flutterApi { event(api, id) }
    }
  }

  // iOS calls this for every word it is about to speak.
  public func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer,
    willSpeakRangeOfSpeechString characterRange: NSRange,
    utterance: AVSpeechUtterance
  ) {
    let start = Int64(characterRange.location)
    let end = Int64(characterRange.location + characterRange.length)
    send(utterance) { api, id in
      api.onWordRange(utteranceId: id, start: start, end: end) { _ in }
    }
  }

  // iOS calls this when the whole text is finished.
  public func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance
  ) {
    send(utterance) { api, id in api.onDone(utteranceId: id) { _ in } }
  }

  // After our own stop, Dart ignores this id. So this error reaches
  // the app only when iOS itself stopped the voice. We wait a little, because a
  // phone call also ends here, and then Dart first hears about the call.
  public func speechSynthesizer(
    _ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance
  ) {
    DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
      self.send(utterance) { api, id in
        api.onError(utteranceId: id, code: "synthesis-failed", message: "iOS stopped the voice") {
          _ in
        }
      }
    }
  }
}
