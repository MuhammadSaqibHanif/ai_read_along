import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

const _wordStyle = TextStyle(backgroundColor: Color(0xFF00FF00));
const _sentenceStyle = TextStyle(backgroundColor: Color(0xFFEEEEEE));

// All texts on the screen that have this style, for example the spoken word.
List<String> _styled(WidgetTester tester, TextStyle style) {
  final found = <String>[];
  bool look(InlineSpan span) {
    if (span.style == style) found.add(span.toPlainText());
    return span.visitDirectChildren(look);
  }

  for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
    look(text.text);
  }
  return found;
}

// Taps in the middle of a word.
Future<void> _tapWord(WidgetTester tester, String word) async {
  final finder = find.textContaining(word, findRichText: true);
  final paragraph = tester.renderObject<RenderParagraph>(finder);
  final start = paragraph.text.toPlainText().indexOf(word);
  final box = paragraph
      .getBoxesForSelection(
        TextSelection(baseOffset: start, extentOffset: start + word.length),
      )
      .first
      .toRect();
  await tester.tapAt(paragraph.localToGlobal(box.center));
  await tester.pump();
}

void main() {
  late FakeHost host;
  late AiReadAlong readAlong;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
  });

  Future<void> show(
    WidgetTester tester, {
    String? markdown,
    List<SpeechPart>? parts,
    ScrollController? scroll,
    bool tapToRead = true,
    void Function(SpeechException)? onError,
  }) =>
      tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              controller: scroll,
              child: ReadAlongText(
                readAlong: readAlong,
                markdown: markdown,
                parts: parts,
                wordStyle: _wordStyle,
                sentenceStyle: _sentenceStyle,
                tapToRead: tapToRead,
                onError: onError,
              ),
            ),
          ),
        ),
      );

  // Two pumps: one for the stream event, one for the new frame.
  Future<void> settle(WidgetTester tester) async {
    await tester.pump();
    await tester.pump();
  }

  testWidgets('shows clean text, one line per paragraph', (tester) async {
    await show(tester, markdown: '# Title\n\nSome **bold** text. More.');
    expect(find.text('Title', findRichText: true), findsOneWidget);
    expect(
      find.text('Some bold text. More.', findRichText: true),
      findsOneWidget,
    );
    expect(_styled(tester, _sentenceStyle), isEmpty);
  });

  testWidgets('highlights the sentence, then the word', (tester) async {
    const text = 'Hello you. Second one.';
    await show(tester, markdown: text);
    unawaited(readAlong.speakMarkdown(text));
    await settle(tester);
    // No word yet: some phones never send one.
    expect(_styled(tester, _sentenceStyle), ['Hello you.']);
    expect(_styled(tester, _wordStyle), isEmpty);

    readAlong.onWordRange(host.id, 6, 9);
    await settle(tester);
    expect(_styled(tester, _wordStyle), ['you']);

    await readAlong.pause();
    await settle(tester);
    expect(_styled(tester, _wordStyle), ['you']); // stays after pause

    await readAlong.stop();
    await settle(tester);
    expect(_styled(tester, _sentenceStyle), isEmpty);
    expect(_styled(tester, _wordStyle), isEmpty);
  });

  testWidgets('light text gets the highlight for a dark page', (tester) async {
    Future<Color?> sentenceColor(Color textColor) async {
      await tester.pumpWidget(
        // No Material and no Theme here: the widget must work without them.
        Directionality(
          textDirection: TextDirection.ltr,
          child: ReadAlongText(
            readAlong: readAlong,
            markdown: 'Hello.',
            style: TextStyle(color: textColor),
          ),
        ),
      );
      unawaited(readAlong.speakMarkdown('Hello.'));
      await settle(tester);
      Color? found;
      bool look(InlineSpan span) {
        found = span.style?.backgroundColor ?? found;
        return span.visitDirectChildren(look);
      }

      look(tester.widget<RichText>(find.byType(RichText)).text);
      await readAlong.stop();
      await settle(tester);
      return found;
    }

    expect(
      await sentenceColor(const Color(0xDD000000)),
      const Color(0x40FFD54F),
    );
    expect(
      await sentenceColor(const Color(0xFFFFFFFF)),
      const Color(0x26FFC107),
    );
  });

  testWidgets('a sentence with two scripts is one sentence', (tester) async {
    const text = 'We say مرحبا here. Next.';
    await show(tester, markdown: text);
    unawaited(readAlong.speakMarkdown(text));
    await settle(tester);
    expect(_styled(tester, _sentenceStyle), ['We say مرحبا here.']);
    await readAlong.stop();
  });

  testWidgets('ignores strange places from the speech engine', (tester) async {
    await show(tester, markdown: 'Hello.');
    unawaited(readAlong.speakMarkdown('Hello.'));
    await settle(tester);
    readAlong.onWordRange(host.id, 3, 99);
    await settle(tester);
    expect(_styled(tester, _wordStyle), isEmpty);
    expect(_styled(tester, _sentenceStyle), ['Hello.']);
    await readAlong.stop();
  });

  testWidgets('does not highlight when another text is read', (tester) async {
    await show(tester, markdown: 'My text.');
    unawaited(readAlong.speakMarkdown('Other text.'));
    await settle(tester);
    expect(_styled(tester, _sentenceStyle), isEmpty);
    await readAlong.stop();
  });

  testWidgets('finds the place when it opens during reading', (tester) async {
    unawaited(readAlong.speakMarkdown('Hello you.'));
    await tester.pump();
    readAlong.onWordRange(host.id, 0, 5);
    await show(tester, markdown: 'Hello you.');
    expect(_styled(tester, _wordStyle), ['Hello']);
    await readAlong.stop();
  });

  testWidgets('a new text removes the old highlight', (tester) async {
    await show(tester, markdown: 'Hello you.');
    unawaited(readAlong.speakMarkdown('Hello you.'));
    await settle(tester);
    await show(tester, markdown: 'Goodbye.');
    await settle(tester);
    expect(find.text('Goodbye.', findRichText: true), findsOneWidget);
    expect(_styled(tester, _sentenceStyle), isEmpty);
    await readAlong.stop();
  });

  testWidgets('shows a stream while it arrives', (tester) async {
    await show(tester);
    final chunks = StreamController<String>();
    unawaited(readAlong.speakStream(chunks.stream));
    chunks.add('One. Two.\n\nThree. ');
    await settle(tester);
    expect(find.text('One. Two.', findRichText: true), findsOneWidget);
    expect(find.text('Three.', findRichText: true), findsOneWidget);
    expect(_styled(tester, _sentenceStyle), ['One.']);
    await readAlong.stop();
    unawaited(chunks.close()); // do not wait: test time stands still
  });

  testWidgets('Arabic goes from right to left', (tester) async {
    await show(tester, markdown: 'Hello.\n\nمرحبا بالعالم');
    RichText line(String text) =>
        tester.widget(find.text(text, findRichText: true));
    expect(line('Hello.').textDirection, TextDirection.ltr);
    expect(line('مرحبا بالعالم').textDirection, TextDirection.rtl);
  });

  group('tap', () {
    testWidgets('starts the reading from the word', (tester) async {
      await show(tester, markdown: 'One two. Three four.');
      await _tapWord(tester, 'four');
      await settle(tester);
      expect(host.texts, ['four.']);
      expect(_styled(tester, _sentenceStyle), ['Three four.']);
      await readAlong.stop();
    });

    testWidgets('jumps to the word during the reading', (tester) async {
      await show(tester, markdown: 'One two. Three four.');
      unawaited(readAlong.speakMarkdown('One two. Three four.'));
      await settle(tester);
      await _tapWord(tester, 'Three');
      await settle(tester);
      expect(host.texts, ['One two.', 'Three four.']);
      await readAlong.stop();
    });

    testWidgets('on the empty space does nothing', (tester) async {
      await show(tester, markdown: 'Hi.');
      final line = tester.getRect(find.text('Hi.', findRichText: true));
      await tester.tapAt(line.centerRight - const Offset(5, 0));
      await settle(tester);
      expect(host.texts, isEmpty);
    });

    testWidgets('can be turned off', (tester) async {
      await show(tester, markdown: 'One two.', tapToRead: false);
      await _tapWord(tester, 'two');
      await settle(tester);
      expect(host.texts, isEmpty);
    });

    testWidgets('gives an error to onError', (tester) async {
      readAlong = AiReadAlong(host: FakeHost(failWith: 'voice-not-installed'));
      final errors = <SpeechException>[];
      await show(tester, markdown: 'One two.', onError: errors.add);
      await _tapWord(tester, 'two');
      await settle(tester);
      expect(errors.single.error, SpeechError.voiceNotInstalled);
    });
  });

  group('auto-scroll', () {
    final text = [for (var i = 0; i < 60; i++) 'Line number $i.'].join('\n\n');

    // Lets the voice speak the paragraph with this number.
    Future<void> speakLine(WidgetTester tester, int line) async {
      unawaited(readAlong.speakFrom(line * 2)); // a Pause is between the lines
      await tester.pumpAndSettle();
    }

    testWidgets('follows the voice', (tester) async {
      final scroll = ScrollController();
      await show(tester, markdown: text, scroll: scroll);
      unawaited(readAlong.speakMarkdown(text));
      await tester.pumpAndSettle();
      expect(scroll.offset, 0); // the first line is on the screen already

      await speakLine(tester, 40);
      expect(scroll.offset, greaterThan(0));
      final line = tester.getRect(
        find.text('Line number 40.', findRichText: true),
      );
      expect(line.top, inInclusiveRange(0, 600));
      await readAlong.stop();
    });

    testWidgets('waits when the user scrolls away', (tester) async {
      final scroll = ScrollController();
      await show(tester, markdown: text, scroll: scroll);
      unawaited(readAlong.speakMarkdown(text));
      await tester.pumpAndSettle();
      await tester.drag(
        find.byType(SingleChildScrollView),
        const Offset(0, -900),
      );
      await tester.pumpAndSettle();
      final place = scroll.offset;
      expect(place, greaterThan(500));

      await speakLine(tester, 1);
      expect(scroll.offset, place); // we do not pull the user back

      // The user comes back to the spoken word: follow again.
      scroll.jumpTo(0);
      await speakLine(tester, 2);
      await speakLine(tester, 40);
      expect(scroll.offset, greaterThan(500));
      await readAlong.stop();
    });

    testWidgets('works without a scroll view', (tester) async {
      await tester.pumpWidget(
        MaterialApp(home: ReadAlongText(readAlong: readAlong, markdown: 'Hi.')),
      );
      unawaited(readAlong.speakMarkdown('Hi.'));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      await readAlong.stop();
    });
  });
}
