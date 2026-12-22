import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';

// A fake "phone": it only remembers what we asked it to speak.
class FakeHost extends ReadAlongHostApi {
  final spoken = <SpeakRequest>[];

  @override
  Future<void> speak(SpeakRequest request) async => spoken.add(request);

  @override
  Future<void> stop() async {}

  List<String> get texts => spoken.map((r) => r.text).toList();
}

// The pause between 2 sentences is 300 ms, so we wait a bit longer.
Future<void> waitForSentencePause() =>
    Future<void>.delayed(const Duration(milliseconds: 450));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('speakStream speaks each sentence when it is complete', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    final controller = StreamController<String>();
    final playing = readAlong.speakStream(controller.stream);

    controller.add('Hello wor');
    await pumpEventQueue();
    expect(host.texts, isEmpty); // no complete sentence yet

    controller.add('ld. How are you?');
    await pumpEventQueue();
    expect(host.texts, ['Hello world.']); // "How are you?" may still grow

    readAlong.onDone(); // the first sentence finished
    await controller.close(); // the stream ends, so the rest is a sentence
    await waitForSentencePause();
    expect(host.texts, ['Hello world.', 'How are you?']);

    readAlong.onDone();
    await playing;
  });

  test('Markdown is cleaned before speaking', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    final controller = StreamController<String>();
    final playing = readAlong.speakStream(controller.stream);

    controller.add('Here are **3 tips**. ');
    await pumpEventQueue();
    expect(host.texts, ['Here are 3 tips.']);

    readAlong.onDone();
    await controller.close();
    await playing;
  });

  test('stop ends the stream and later chunks are ignored', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    final controller = StreamController<String>();
    final playing = readAlong.speakStream(controller.stream);

    controller.add('One. ');
    await pumpEventQueue();
    expect(host.texts, ['One.']);

    await readAlong.stop();
    controller.add('Two. '); // arrives after stop
    await pumpEventQueue();
    await playing;
    expect(host.texts, ['One.']);
    await controller.close();
  });

  test(
    'pause while waiting for text keeps collecting, resume continues',
    () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final controller = StreamController<String>();
      final playing = readAlong.speakStream(controller.stream);

      controller.add('One. ');
      await pumpEventQueue();
      readAlong.onDone(); // "One." finished, now we wait for more text
      await pumpEventQueue();

      await readAlong.pause();
      controller.add('Two. '); // arrives while paused
      await pumpEventQueue();
      expect(host.texts, ['One.']); // not spoken while paused

      final resumed = readAlong.resume();
      await waitForSentencePause();
      expect(host.texts, ['One.', 'Two.']);

      readAlong.onDone();
      await controller.close();
      await resumed;
      await playing;
    },
  );
}
