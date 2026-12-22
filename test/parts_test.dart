import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter_test/flutter_test.dart';

// A fake "phone": it speaks nothing and only answers.
class FakeHost extends ReadAlongHostApi {
  @override
  Future<void> speak(SpeakRequest request) async {}

  @override
  Future<void> stop() async {}
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('parts grows while a stream arrives', () async {
    final readAlong = AiReadAlong(host: FakeHost());
    final controller = StreamController<String>();
    final playing = readAlong.speakStream(controller.stream);
    expect(readAlong.parts, isEmpty);

    controller.add('Hello. ');
    await pumpEventQueue();
    expect(readAlong.parts.length, 1);
    expect((readAlong.parts.first as Words).text, 'Hello.');

    await readAlong.stop();
    await playing;
    await controller.close();
  });

  test('the list from parts cannot be changed', () {
    final readAlong = AiReadAlong(host: FakeHost());
    expect(
      () => readAlong.parts.add(const Pause(Duration.zero)),
      throwsUnsupportedError,
    );
  });

  test('partsChanged fires when a sentence of a stream is complete', () async {
    final readAlong = AiReadAlong(host: FakeHost());
    var count = 0;
    final sub = readAlong.partsChanged.listen((_) => count++);
    final controller = StreamController<String>();
    final playing = readAlong.speakStream(controller.stream);
    await pumpEventQueue();
    final afterStart = count; // the start clears the list: 1 event

    controller.add('Hello wor');
    await pumpEventQueue();
    expect(count, afterStart); // no complete sentence yet

    controller.add('ld. ');
    await pumpEventQueue();
    expect(count, afterStart + 1);
    expect((readAlong.parts.single as Words).text, 'Hello world.');

    await readAlong.stop();
    await playing;
    await controller.close();
    await sub.cancel();
  });
}
