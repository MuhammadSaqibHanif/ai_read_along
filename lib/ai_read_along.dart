import 'ai_read_along_platform_interface.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/model/speech_part.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';

class AiReadAlong {
  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }
}
