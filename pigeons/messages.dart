import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut:
        'android/src/main/kotlin/io/github/muhammadsaqibhanif/ai_read_along/Messages.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'io.github.muhammadsaqibhanif.ai_read_along',
    ),
    swiftOut: 'ios/ai_read_along/Sources/ai_read_along/Messages.g.swift',
  ),
)
// What Dart asks the phone to say.
class SpeakRequest {
  SpeakRequest({
    required this.utteranceId,
    required this.text,
    required this.languageTag,
    required this.speed,
    required this.pitch,
    required this.volume,
    required this.voiceId,
    required this.audioMode,
  });
  // A new number for every request. Every event brings it back,
  // so a late event of an old text cannot move the new highlight.
  int utteranceId;
  String text;
  String languageTag; // for example "en-US" or "ar"
  double speed; // 1.0 = normal
  double pitch; // 1.0 = normal, 2.0 = high, 0.5 = low
  double volume; // 0.0 to 1.0
  String? voiceId; // null = the phone chooses
  ReadAlongAudioMode audioMode;
}

/// What happens to other sound, for example music, while the voice reads.
enum ReadAlongAudioMode {
  /// Other apps pause, and most of them go on when the reading ends.
  pauseOthers,

  /// Other apps play more quietly while the voice reads.
  duckOthers,

  /// Other apps play on as before.
  mixWithOthers,

  /// The package does not touch the sound settings. Use it if your app has its
  /// own player, or a package like `audio_session`.
  manual,
}

/// Can the phone speak a language now?
enum VoiceStatus {
  /// The voice is on the phone.
  ready,

  /// The phone knows this language, but its voice is not downloaded yet.
  /// Android only. With internet, some phones can already read the text.
  needsDownload,

  /// The phone has no voice for this language.
  notSupported,
}

/// Is a voice male or female?
enum VoiceGender {
  /// A voice that sounds like a man.
  male,

  /// A voice that sounds like a woman.
  female,
}

// One voice of the phone. The app gets it as a PhoneVoice.
class VoiceData {
  VoiceData({
    required this.id,
    required this.name,
    required this.languageTag,
    required this.quality,
    required this.needsInternet,
    required this.isInstalled,
    this.gender,
  });
  String id;
  String name;
  String languageTag;
  int quality; // 100 (very low) to 500 (very high), like on Android
  bool needsInternet;
  bool isInstalled;
  VoiceGender? gender; // null = the phone does not tell us (Android)
}

// Dart calls the phone (Kotlin/Swift).
// "@async" = the phone may answer later, and it can answer with an error.
@HostApi()
abstract class ReadAlongHostApi {
  @async
  void speak(SpeakRequest request);
  @async
  bool isLanguageAvailable(String languageTag);
  @async
  VoiceStatus voiceStatus(String languageTag);
  @async
  List<VoiceData> voices();
  @async
  bool openVoiceDownload();
  int maxInputLength();
  void stop();
  // The reading has ended: other apps can have the sound again.
  void releaseAudio();
}

// The phone calls Dart (word highlight comes from here).
@FlutterApi()
abstract class ReadAlongFlutterApi {
  void onWordRange(int utteranceId, int start, int end);
  void onDone(int utteranceId);
  void onError(int utteranceId, String code, String message);
  // Something else needs the sound, for example a phone call.
  void onAudioLost();
  // It is over, and we may read again.
  void onAudioBack();
}
