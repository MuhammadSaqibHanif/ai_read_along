import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/ai_read_along_method_channel.dart';
import 'package:ai_read_along/ai_read_along_platform_interface.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:plugin_platform_interface/plugin_platform_interface.dart';

class MockAiReadAlongPlatform
    with MockPlatformInterfaceMixin
    implements AiReadAlongPlatform {
  @override
  Future<String?> getPlatformVersion() => Future.value('42');
}

// A fake "phone": it only remembers what we asked it to speak.
class FakeHost extends ReadAlongHostApi {
  final spoken = <SpeakRequest>[];

  @override
  Future<void> speak(SpeakRequest request) async => spoken.add(request);

  @override
  Future<void> stop() async {}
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

  test(
    'speakParts plays the parts in order with the voice of each script',
    () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final parts = [
        const Words('Hello', Script.latin),
        const Pause(Duration.zero),
        const Words('مرحبا', Script.arabic),
      ];

      final playing = readAlong.speakParts(parts);
      await pumpEventQueue();
      expect(host.spoken.map((r) => r.languageTag), ['en-US']);

      readAlong.onDone(); // the first part finished
      await pumpEventQueue();
      expect(host.spoken.map((r) => r.languageTag), ['en-US', 'ar-SA']);

      readAlong.onDone(); // the second part finished
      await playing;
    },
  );

  test('pause and resume continue from the word that was speaking', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);

    final playing = readAlong.speakParts([
      const Words('Hello big world', Script.latin),
    ]);
    await pumpEventQueue();
    readAlong.onWordRange(6, 9); // the word "big"

    await readAlong.pause();
    await playing;
    expect(readAlong.isPaused, isTrue);

    final resumed = readAlong.resume();
    await pumpEventQueue();
    expect(host.spoken.last.text, 'big world');

    // "world" is at 4..9 inside "big world", so 10..15 in the full text.
    final future = readAlong.partRanges.first;
    readAlong.onWordRange(4, 9);
    expect(await future, (part: 0, start: 10, end: 15));

    readAlong.onDone();
    await resumed;
    expect(readAlong.isPaused, isFalse);
  });

  test('stop after pause cannot be resumed', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);

    final playing = readAlong.speakParts([const Words('Hi', Script.latin)]);
    await pumpEventQueue();
    await readAlong.pause();
    await playing;

    await readAlong.stop();
    await readAlong.resume(); // does nothing
    expect(host.spoken.length, 1);
  });

  test('pause does not send done, so the highlight can stay', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    var doneCount = 0;
    final sub = readAlong.done.listen((_) => doneCount++);

    final playing = readAlong.speakParts([const Words('Hi', Script.latin)]);
    await pumpEventQueue();
    await readAlong.pause();
    await playing;
    await pumpEventQueue();
    expect(doneCount, 0);

    await readAlong.stop(); // stop does send done
    await pumpEventQueue();
    expect(doneCount, 1);
    await sub.cancel();
  });

  test('stop, then pause, then resume does not crash', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);

    final playing = readAlong.speakParts([
      const Words('A long sentence here', Script.latin),
    ]);
    await pumpEventQueue();
    readAlong.onWordRange(10, 14);
    await readAlong.stop();
    await playing;

    await readAlong.pause(); // nothing is speaking, so nothing happens
    expect(readAlong.isPaused, isFalse);
    await readAlong.resume(); // does nothing
    expect(host.spoken.length, 1);
  });

  test('speaking new parts after a pause starts clean', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);

    final playing = readAlong.speakParts([
      const Words('A long sentence here', Script.latin),
    ]);
    await pumpEventQueue();
    readAlong.onWordRange(12, 20);
    await readAlong.pause();
    await playing;

    final playing2 = readAlong.speakParts([const Words('Hi', Script.latin)]);
    await pumpEventQueue();
    expect(host.spoken.last.text, 'Hi');
    expect(readAlong.isPaused, isFalse);

    readAlong.onDone();
    await playing2;
  });
}
