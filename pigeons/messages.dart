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
  });
  // A new number for every request. Every event brings it back,
  // so a late event of an old text cannot move the new highlight.
  int utteranceId;
  String text;
  String languageTag; // for example "en-US" or "ar"
  double speed; // 1.0 = normal
}

// Dart calls the phone (Kotlin/Swift).
// "@async" = the phone may answer later, and it can answer with an error.
@HostApi()
abstract class ReadAlongHostApi {
  @async
  void speak(SpeakRequest request);
  @async
  bool isLanguageAvailable(String languageTag);
  int maxInputLength();
  void stop();
}

// The phone calls Dart (word highlight comes from here).
@FlutterApi()
abstract class ReadAlongFlutterApi {
  void onWordRange(int utteranceId, int start, int end);
  void onDone(int utteranceId);
  void onError(int utteranceId, String code, String message);
}
