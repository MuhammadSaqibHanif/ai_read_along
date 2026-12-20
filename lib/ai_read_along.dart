import 'src/messages.g.dart';
import 'ai_read_along_platform_interface.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/model/speech_part.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';

class AiReadAlong {
  // The "waiter": it calls the Kotlin "kitchen" through Pigeon.
  final ReadAlongHostApi _host = ReadAlongHostApi();

  Future<void> speak(String text, {String languageTag = 'en-US'}) {
    return _host.speak(SpeakRequest(text: text, languageTag: languageTag));
  }

  Future<void> stop() => _host.stop();

  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }
}
