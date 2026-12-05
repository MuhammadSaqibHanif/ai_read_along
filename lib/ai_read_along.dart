
import 'ai_read_along_platform_interface.dart';

class AiReadAlong {
  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }
}
