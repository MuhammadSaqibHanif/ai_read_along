import 'package:flutter_test/flutter_test.dart';
import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/ai_read_along_platform_interface.dart';
import 'package:ai_read_along/ai_read_along_method_channel.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockAiReadAlongPlatform
    with MockPlatformInterfaceMixin
    implements AiReadAlongPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final AiReadAlongPlatform initialPlatform = AiReadAlongPlatform.instance;

  test('$MethodChannelAiReadAlong is the default instance', () {
    expect(initialPlatform, isInstanceOf<MethodChannelAiReadAlong>());
  });

  test('getPlatformVersion', () async {
    AiReadAlong aiReadAlongPlugin = AiReadAlong();
    MockAiReadAlongPlatform fakePlatform = MockAiReadAlongPlatform();
    AiReadAlongPlatform.instance = fakePlatform;

    expect(await aiReadAlongPlugin.getPlatformVersion(), '42');
  });

  test('partRanges reports the word range with a part index', () async {
    final readAlong = AiReadAlong();
    final future = readAlong.partRanges.first;
    readAlong.onWordRange(2, 5);
    expect(await future, (part: 0, start: 2, end: 5));
  });
}
