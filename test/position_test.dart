import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// Joins the parts again, the way a widget draws them.
String _join(List<SpeechPart> parts) =>
    parts.whereType<Words>().map((w) => w.textBefore + w.text).join();

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('textBefore', () {
    test('gives the full text back', () {
      const texts = [
        'One. Two.  Three.',
        'Title\n\nFirst line.\nSecond line. Same line.\n\n\nLast',
        'We say مرحبا بالعالم, and then go on. (Good!)',
        'Same. Same. Same.',
        '你好。再见。',
      ];
      for (final text in texts) {
        expect(_join(const Segmenter().segment(text)), text);
      }
    });

    test('a stream keeps the paragraphs too', () async {
      final readAlong = AiReadAlong(host: FakeHost());
      final chunks = StreamController<String>();
      unawaited(readAlong.speakStream(chunks.stream));
      for (final chunk in ['One. Tw', 'o.\n', '\nThr', 'ee.\nFour. ', 'Five']) {
        chunks.add(chunk);
      }
      await chunks.close();
      await pumpEventQueue();
      expect(_join(readAlong.parts), 'One. Two.\n\nThree.\nFour. Five');
      await readAlong.stop();
    });
  });

  test('speakMarkdown cleans the text before it speaks', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    unawaited(readAlong.speakMarkdown('**Hello** you.'));
    await pumpEventQueue();
    expect(host.texts, ['Hello you.']);
    await readAlong.stop();
  });

  group('current position', () {
    test('follows the voice, stays after pause, is null after stop', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final starts = <int>[];
      final sub = readAlong.partStarts.listen(starts.add);
      expect(readAlong.currentPart, isNull);

      unawaited(readAlong.speakMarkdown('Hello you.'));
      await pumpEventQueue();
      expect(starts, [0]);
      expect(readAlong.currentPart, 0);
      expect(readAlong.currentWord, isNull);

      readAlong.onWordRange(host.id, 6, 9);
      await readAlong.pause();
      expect(readAlong.currentPart, 0);
      expect(readAlong.currentWord, (part: 0, start: 6, end: 9));

      await readAlong.stop();
      expect(readAlong.currentPart, isNull);
      expect(readAlong.currentWord, isNull);
      await sub.cancel();
    });

    test('is null after the end', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final reading = readAlong.speakMarkdown('Hello.');
      await pumpEventQueue();
      readAlong.onDone(host.id);
      await reading;
      expect(readAlong.currentPart, isNull);
    });
  });

  group('speakFrom', () {
    test('jumps while reading, and word places stay correct', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      var dones = 0;
      final sub = readAlong.done.listen((_) => dones++);
      final first = readAlong.speakMarkdown('One two. Three four.');
      await pumpEventQueue();

      unawaited(readAlong.speakFrom(2, offset: 6));
      await first; // the old reading ends
      await pumpEventQueue();
      expect(host.texts, ['One two.', 'four.']);
      expect(host.stops, 1);
      expect(dones, 0); // we still read, so no "done"

      readAlong.onWordRange(host.id, 0, 4);
      expect(readAlong.currentWord, (part: 2, start: 6, end: 10));
      await readAlong.stop();
      await sub.cancel();
    });

    test('works after pause and after the end', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      unawaited(readAlong.speakMarkdown('One two.'));
      await pumpEventQueue();
      await readAlong.pause();
      final reading = readAlong.speakFrom(0, offset: 4);
      await pumpEventQueue();
      expect(readAlong.isPaused, isFalse);
      expect(host.texts.last, 'two.');
      readAlong.onDone(host.id);
      await reading;

      unawaited(readAlong.speakFrom(0));
      await pumpEventQueue();
      expect(host.texts.last, 'One two.');
      await readAlong.stop();
    });

    test('an open stream keeps collecting text', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final chunks = StreamController<String>();
      unawaited(readAlong.speakStream(chunks.stream));
      chunks.add('One. Two. ');
      await pumpEventQueue();
      unawaited(readAlong.speakFrom(2));
      chunks.add('Three. ');
      await pumpEventQueue();
      expect(host.texts, ['One.', 'Two.']);
      expect(readAlong.parts.whereType<Words>().length, 3);
      await readAlong.stop();
      await chunks.close();
    });

    test('does not accept a part that is not there', () {
      final readAlong = AiReadAlong(host: FakeHost());
      expect(() => readAlong.speakFrom(0), throwsRangeError);
    });
  });
}
