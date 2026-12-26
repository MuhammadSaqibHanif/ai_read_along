import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// Bugs that we found before 1.0.0, with thousands of random texts and random
// button presses. Each test failed before its fix.

// One line for each part, so a failed test is easy to read.
List<String> show(List<SpeechPart> parts) => [
      for (final part in parts)
        switch (part) {
          Pause(:final duration) => '${duration.inMilliseconds} ms',
          Words(:final text, :final textBefore, :final formats) => [
              '$textBefore<$text>',
              for (final f in formats) '${f.start}-${f.end} ${f.format.name}',
            ].join(' '),
        },
    ];

String textOf(List<SpeechPart> parts) =>
    parts.whereType<Words>().map((w) => w.textBefore + w.text).join();

// Sends [text] letter by letter, like a slow AI.
Future<List<SpeechPart>> streamed(String text) async {
  final readAlong = AiReadAlong(host: FakeHost());
  final chunks = StreamController<String>();
  unawaited(readAlong.speakStream(chunks.stream));
  text.split('').forEach(chunks.add);
  await chunks.close();
  final parts = readAlong.parts;
  await readAlong.dispose();
  return parts;
}

// A phone that fails after [good] requests.
class _FailsLater extends FakeHost {
  _FailsLater(this.good, {this.code = 'voice-not-installed'});

  final int good;
  final String code;

  @override
  Future<void> speak(SpeakRequest request) async {
    if (spoken.length == good) throw PlatformException(code: code);
    return super.speak(request);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('a streamed text gives the same parts as a full text', () {
    for (final (name, text, shown) in [
      ('short words in bold', '**Dr. Ali** is here.', 'Dr. Ali is here.'),
      ('a name in a heading', '# J. K. Rowling', 'J. K. Rowling'),
      (
        'a question in a link',
        'Read [What is it? A guide](https://a.b/c).',
        'Read What is it? A guide.',
      ),
      (
        'a dot in code',
        'Use `print("Hi. **You")` here.',
        'Use print("Hi. **You") here.',
      ),
      ('a number in a heading', '## 1. Start\n\nText.', '1. Start\n\nText.'),
      (
        'dots in a table',
        '| No. | Name |\n|---|---|\n| 1 | Fast. |\n| 2 | B |',
        'No. Name\n1, Fast.\n2, B',
      ),
      ('a list without dots', '- One\n- Two\n\nEnd', 'One\nTwo\n\nEnd'),
      ('a line with only signs', 'One\n\n...\n\nTwo', 'One\n\n...\n\nTwo'),
      ('a line between texts', 'One.\n---\n\nTwo.', 'One.\n\n\nTwo.'),
      (
        'new lines from Windows',
        '# A\r\n\r\n| a | b |\r\n|---|---|\r\n| 1 | 2 |',
        'A\n\na, b\n1, 2',
      ),
    ]) {
      test(name, () async {
        final full = AiReadAlong.partsOf(text);
        expect(textOf(full), shown);
        expect(show(await streamed(text)), show(full));
      });
    }
  });

  test('a list without dots does not wait for the end of the list', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('- One\n- T'), ['- One']);
    expect(buffer.add('wo\n\n'), ['- Two']);
  });

  test('a short word after a quote sign does not end the sentence', () {
    expect(
        const TextSplitter().split('He said "Dr. Ali is here".'), hasLength(1));
  });

  test('bold ends after a web address, and starts after a number', () {
    expect(show(AiReadAlong.partsOf('**https://dart.dev/guides** is good')),
        ['<dart.dev is good> 0-8 bold']);
    expect(show(AiReadAlong.partsOf('In 2024 **5 apps** came')),
        ['<In 2024 5 apps came> 8-14 bold']);
    expect(show(AiReadAlong.partsOf('2 ** 3 and 2**3')), ['<2 ** 3 and 2**3>']);
  });

  group('stream', () {
    test('the text still arrives when the voice has failed', () async {
      final readAlong = AiReadAlong(host: _FailsLater(0));
      final chunks = StreamController<String>();
      final reading = readAlong.speakStream(chunks.stream);
      final failed = expectLater(reading, throwsA(isA<SpeechException>()));
      chunks.add('One. Two. ');
      await failed; // at once, before the stream ends
      expect(readAlong.state.value, ReadAlongState.failed);

      chunks.add('Three. Fo');
      await pumpEventQueue();
      expect(textOf(readAlong.parts), 'One. Two. Three.');
      chunks.add('ur');
      await chunks.close();
      expect(textOf(readAlong.parts), 'One. Two. Three. Four');
      expect(readAlong.state.value, ReadAlongState.failed);
      await readAlong.dispose();
    });

    test('after a phone call it can go on with the full text', () async {
      final host = _FailsLater(0, code: 'audio-busy');
      final readAlong = AiReadAlong(host: host);
      final chunks = StreamController<String>();
      final reading = readAlong.speakStream(chunks.stream);
      final failed = expectLater(reading, throwsA(isA<SpeechException>()));
      chunks.add('One. Two. ');
      await failed;
      expect(readAlong.isPaused, isTrue);
      chunks.add('Three.');
      await chunks.close();
      expect(textOf(readAlong.parts), 'One. Two. Three.');
      await readAlong.dispose();
    });

    test('an error of the stream keeps the text that has arrived', () async {
      final readAlong = AiReadAlong(host: FakeHost());
      final chunks = StreamController<String>();
      final reading = readAlong.speakStream(chunks.stream);
      final failed = expectLater(reading, throwsA('no internet'));
      chunks
        ..add('One. And tw')
        ..addError('no internet');
      await failed;
      expect(textOf(readAlong.parts), 'One. And tw');
      await readAlong.dispose();
    });

    test('ends when a new stream replaces it', () async {
      final readAlong = AiReadAlong(host: FakeHost());
      final old = StreamController<String>();
      var ended = false;
      unawaited(
        readAlong.speakStream(old.stream).whenComplete(() => ended = true),
      );
      await pumpEventQueue();
      unawaited(readAlong.speakStream(StreamController<String>().stream));
      await pumpEventQueue();
      expect(ended, isTrue);
      await readAlong.dispose();
    });
  });

  group('after a change of the speed the old voice does not go on', () {
    test('when the new request fails', () async {
      final host = _FailsLater(1);
      final readAlong = AiReadAlong(host: host);
      final failed = expectLater(
        readAlong.speak('One two'),
        throwsA(isA<SpeechException>()),
      );
      await pumpEventQueue();
      final stops = host.stops;
      readAlong.speed = 2;
      await failed;
      expect(host.stops, stops + 1);
      await readAlong.dispose();
    });

    test('when the next text has nothing to read', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      unawaited(readAlong.speak('One two'));
      await pumpEventQueue();
      readAlong.speed = 2;
      final stops = host.stops;
      unawaited(readAlong.speakMarkdown('---'));
      expect(host.stops, stops + 1);
      await readAlong.dispose();
    });
  });

  testWidgets('the play bar fits in a very small place', (tester) async {
    final readAlong = AiReadAlong(host: FakeHost());
    Widget page(Widget child) => MediaQuery(
          data: const MediaQueryData(),
          child: Directionality(
            textDirection: TextDirection.ltr,
            child: Center(child: child),
          ),
        );
    final bar = ReadAlongPlayBar(readAlong: readAlong, onPlay: () {});
    await tester.pumpWidget(page(SizedBox(width: 200, child: bar)));
    expect(tester.takeException(), isNull);
    // In a row there is no limit for the width.
    await tester.pumpWidget(
      page(Row(mainAxisSize: MainAxisSize.min, children: [bar])),
    );
    expect(tester.takeException(), isNull);
    expect(tester.getSize(find.byType(ReadAlongPlayBar)), const Size(280, 56));
    await tester.pumpWidget(const SizedBox());
    await readAlong.dispose();
  });
}
