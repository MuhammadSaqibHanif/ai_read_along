import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// Dart saves an emoji as two halves. Some Android voices send a word range
// that ends in the middle, and half an emoji breaks the text on the screen.
void main() {
  const text = 'A smile 😀 and more.'; // the emoji is at 8 and 9
  late FakeHost host;
  late AiReadAlong readAlong;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
  });

  for (final (name, start, end) in [
    ('the first half', 8, 9),
    ('the second half', 9, 10),
    ('a space and the first half', 7, 9),
    ('the second half and a space', 9, 11),
  ]) {
    test('a range with $name gets the whole emoji', () async {
      final words = <String>[];
      readAlong.wordRanges
          .listen((w) => words.add(text.substring(w.start, w.end)));
      unawaited(readAlong.speak(text));
      await pumpEventQueue();
      readAlong.onWordRange(host.id, start, end);
      await pumpEventQueue();
      expect(words.single.trim(), '😀');
    });
  }

  test('the voice gets spaces for an emoji, so positions stay right', () async {
    unawaited(readAlong.speak(text));
    await pumpEventQueue();
    expect(host.texts.single, 'A smile    and more.');
    // A phone that counts letters (not Dart places) now sends the same number.
    final spoken = host.texts.single;
    expect(spoken.runes.length, spoken.length);
    expect(spoken.indexOf('and'), text.indexOf('and'));
  });

  test('pause on an emoji continues after it', () async {
    unawaited(readAlong.speak(text));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 9, 10);
    await readAlong.pause();
    unawaited(readAlong.resume());
    await pumpEventQueue();
    expect(host.texts.last.trim(), 'and more.');
    readAlong.onWordRange(host.id, 3, 6);
    expect(readAlong.currentWord, (part: 0, start: 11, end: 14));
  });

  test('a text with only emojis is not sent to the phone', () async {
    await readAlong.speak('🎉🎉');
    expect(host.spoken, isEmpty);

    final reading = readAlong.speakMarkdown('🎉\n\nWe did it.');
    await Future<void>.delayed(const Duration(seconds: 1)); // the pause
    expect(host.texts, ['We did it.']);
    readAlong.onDone(host.id);
    await reading;
  });

  test('positions stay right after resume', () async {
    unawaited(readAlong.speak(text));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 2, 7); // "smile"
    await readAlong.pause();
    unawaited(readAlong.resume());
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 6, 7); // half of the emoji in "smile 😀"
    expect(readAlong.currentWord, (part: 0, start: 8, end: 10));
  });

  test('a strange range from the phone does not crash', () async {
    unawaited(readAlong.speak(text));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 0, 999);
    readAlong.onWordRange(host.id, 999, 1000);
  });

  testWidgets('the widget shows the text while it reads an emoji',
      (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: ReadAlongText(readAlong: readAlong, markdown: text),
        ),
      ),
    );
    unawaited(readAlong.speakMarkdown(text));
    await tester.pump();
    readAlong.onWordRange(host.id, 8, 9);
    // Two pumps: one for the stream event, one for the new frame.
    await tester.pump();
    await tester.pump();
    expect(tester.takeException(), isNull);
    await readAlong.stop();
    await tester.pump();
  });
}
