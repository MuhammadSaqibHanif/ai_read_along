import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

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

    readAlong.onDone(host.id); // the first sentence finished
    await controller.close(); // the stream ends, so the rest is a sentence
    await waitForSentencePause();
    expect(host.texts, ['Hello world.', 'How are you?']);

    readAlong.onDone(host.id);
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

    readAlong.onDone(host.id);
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
      readAlong.onDone(host.id); // "One." finished, now we wait for more text
      await pumpEventQueue();

      await readAlong.pause();
      controller.add('Two. '); // arrives while paused
      await pumpEventQueue();
      expect(host.texts, ['One.']); // not spoken while paused

      final resumed = readAlong.resume();
      await waitForSentencePause();
      expect(host.texts, ['One.', 'Two.']);

      readAlong.onDone(host.id);
      await controller.close();
      await resumed;
      await playing;
    },
  );
}
