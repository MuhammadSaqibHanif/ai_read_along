import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'ai_read_along_platform_interface.dart';

/// An implementation of [AiReadAlongPlatform] that uses method channels.
class MethodChannelAiReadAlong extends AiReadAlongPlatform {
  /// The method channel used to interact with the native platform.
  @visibleForTesting
  final methodChannel = const MethodChannel('ai_read_along');

  @override
  Future<String?> getPlatformVersion() async {
    final version = await methodChannel.invokeMethod<String>(
      'getPlatformVersion',
    );
    return version;
  }
}
