import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    dartOut: 'lib/src/messages.g.dart',
    kotlinOut: 'android/src/main/kotlin/io/github/muhammadsaqibhanif/ai_read_along/Messages.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'io.github.muhammadsaqibhanif.ai_read_along',
    ),
    swiftOut: 'ios/ai_read_along/Sources/ai_read_along/Messages.g.swift',
  ),
)
// What Dart asks the phone to say.
class SpeakRequest {
  SpeakRequest({required this.text, required this.languageTag});
  String text;
  String languageTag; // for example "en-US" or "ar"
}

// Dart calls the phone (Kotlin/Swift).
@HostApi()
abstract class ReadAlongHostApi {
  void speak(SpeakRequest request);
  void stop();
}

// The phone calls Dart (word highlight comes from here).
@FlutterApi()
abstract class ReadAlongFlutterApi {
  void onWordRange(int start, int end);
  void onDone();
}
