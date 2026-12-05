import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'ai_read_along_method_channel.dart';

abstract class AiReadAlongPlatform extends PlatformInterface {
  /// Constructs a AiReadAlongPlatform.
  AiReadAlongPlatform() : super(token: _token);

  static final Object _token = Object();

  static AiReadAlongPlatform _instance = MethodChannelAiReadAlong();

  /// The default instance of [AiReadAlongPlatform] to use.
  ///
  /// Defaults to [MethodChannelAiReadAlong].
  static AiReadAlongPlatform get instance => _instance;

  /// Platform-specific implementations should set this with their own
  /// platform-specific class that extends [AiReadAlongPlatform] when
  /// they register themselves.
  static set instance(AiReadAlongPlatform instance) {
    PlatformInterface.verifyToken(instance, _token);
    _instance = instance;
  }

  Future<String?> getPlatformVersion() {
    throw UnimplementedError('platformVersion() has not been implemented.');
  }
}
