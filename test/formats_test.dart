import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// The formats of a text, easy to read: "bold: 3 tips".
List<String> _formats(List<SpeechPart> parts) => [
      for (final part in parts.whereType<Words>())
        for (final (:start, :end, :format) in part.formats)
          '${format.name}: ${part.text.substring(start, end)}',
    ];

List<String> _of(String markdown) => _formats(AiReadAlong.partsOf(markdown));

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('partsOf remembers', () {
    test('bold, italic, deleted text and code', () {
      expect(
        _of('A **b c** *d* __e__ _f_ ~~g~~ `h()` ***i***'),
        [
          'bold: b c',
          'italic: d',
          'bold: e',
          'italic: f',
          'strikethrough: g',
          'code: h()',
          'bold: i',
          'italic: i',
        ],
      );
    });

    test('headings and list items', () {
      expect(_of('# One\n## Two ##\n###### Six\ntext\n- a\n* b\n1. c'), [
        'heading1: One',
        'heading2: Two',
        'heading6: Six',
        'listItem: a',
        'listItem: b',
      ]);
    });

    test('every line of a code block', () {
      expect(
        _of('Look:\n```dart\nfinal **a** = 1;\n\nprint(a);\n```\nDone.'),
        ['code: final **a** = 1;', 'code: print(a);'],
      );
    });

    test('bold text with more sentences and languages', () {
      expect(_of('**One. Two مرحبا.** Three.'), [
        'bold: One.',
        'bold: Two',
        'bold: مرحبا.',
      ]);
    });

    test('a bold text without an end stops with the paragraph', () {
      expect(_of('**One\n\nTwo'), ['bold: One']);
      expect(_of('- **One\n- Two'), [
        'bold: One',
        'listItem: One',
        'listItem: Two',
      ]);
    });

    test('nothing in normal text', () {
      expect(
          _of('5 * 3 = 15, 2 ** 3, snake_case_name. A * b. \\*c\\*'), isEmpty);
    });
  });

  test('a stream gives the same parts as the full text', () async {
    const markdown = '# Big *title*\n\n'
        'Here are **3 tips. Read them.** Then:\n\n'
        '- **Ask:** use `print()` and مرحبا **بكم**.\n'
        '- Say ~~no~~ yes. Go on.\n\n'
        '```\nfoo(1);\nbar();\n```\n\n'
        'The *end.*';
    final readAlong = AiReadAlong(host: FakeHost());
    addTearDown(readAlong.dispose);
    readAlong.speakStream(Stream.fromIterable(markdown.split(''))).ignore();
    await pumpEventQueue(times: 400);
    expect(readAlong.parts, AiReadAlong.partsOf(markdown));
    expect(_formats(readAlong.parts), contains('bold: Read them.'));
  });

  test('parts with other formats are not equal', () {
    const bold = Words('a', Script.latin, null, ' ', [
      (start: 0, end: 1, format: TextFormat.bold),
    ]);
    expect(bold, isNot(const Words('a', Script.latin)));
  });

  group('ReadAlongText', () {
    late FakeHost host;
    late AiReadAlong readAlong;
    setUp(() {
      host = FakeHost();
      readAlong = AiReadAlong(host: host);
    });

    Future<void> show(
      WidgetTester tester,
      String markdown, {
      bool showFormats = true,
      Map<TextFormat, TextStyle> formatStyles = const {},
      TextStyle? wordStyle,
    }) =>
        tester.pumpWidget(
          Directionality(
            textDirection: TextDirection.ltr,
            child: MediaQuery(
              data: const MediaQueryData(),
              child: Align(
                alignment: Alignment.topLeft,
                child: ReadAlongText(
                  readAlong: readAlong,
                  markdown: markdown,
                  style: const TextStyle(fontSize: 20),
                  showFormats: showFormats,
                  formatStyles: formatStyles,
                  wordStyle: wordStyle,
                ),
              ),
            ),
          ),
        );

    // The full style of a word, as it is drawn.
    TextStyle styleOf(WidgetTester tester, String word) {
      final text = tester.widget<RichText>(
        find.textContaining(word, findRichText: true),
      );
      final place = text.text.toPlainText().indexOf(word);
      var offset = 0;
      TextStyle? found;
      void look(InlineSpan span, TextStyle style) {
        final own = style.merge(span.style);
        final length = (span as TextSpan).text?.length ?? 0;
        if (length > 0 && place >= offset && place < offset + length) {
          found = own;
        }
        offset += length;
        for (final child in span.children ?? const <InlineSpan>[]) {
          look(child, own);
        }
      }

      look(text.text, const TextStyle());
      return found!;
    }

    testWidgets('shows bold text, headings and code', (tester) async {
      await show(tester, '# Title\n\nOne **two** *three* `four`');
      expect(styleOf(tester, 'Title').fontSize, 30);
      expect(styleOf(tester, 'Title').fontWeight, FontWeight.bold);
      expect(styleOf(tester, 'One').fontWeight, isNot(FontWeight.bold));
      expect(styleOf(tester, 'One').fontSize, 20);
      expect(styleOf(tester, 'two').fontWeight, FontWeight.bold);
      expect(styleOf(tester, 'three').fontStyle, FontStyle.italic);
      expect(styleOf(tester, 'four').fontFamily, 'monospace');
    });

    testWidgets('a list item has a dot, on the side of its language',
        (tester) async {
      await show(tester, '- Small apps\n- مرحبا');
      final dots = find.text('•', findRichText: true);
      expect(dots, findsNWidgets(2));
      Rect rect(String text) =>
          tester.getRect(find.text(text, findRichText: true));
      expect(
          tester.getRect(dots.first).left, lessThan(rect('Small apps').left));
      expect(tester.getRect(dots.last).left, greaterThan(rect('مرحبا').left));
    });

    testWidgets('the spoken word keeps its format and its own color',
        (tester) async {
      const red = Color(0xFFFF0000);
      const blue = Color(0xFF0000FF);
      await show(
        tester,
        'One **two three**',
        wordStyle: const TextStyle(color: red),
        formatStyles: const {TextFormat.bold: TextStyle(color: blue)},
      );
      readAlong.speakMarkdown('One **two three**').ignore();
      await tester.pump();
      readAlong.onWordRange(host.id, 4, 7);
      await tester.pump();
      await tester.pump();
      expect(styleOf(tester, 'two').color, red);
      expect(styleOf(tester, 'two').fontWeight, FontWeight.bold);
      expect(styleOf(tester, 'three').color, blue);
    });

    testWidgets('showFormats: false shows plain text', (tester) async {
      await show(tester, '# Title\n\n- One **two**', showFormats: false);
      expect(styleOf(tester, 'Title').fontSize, 20);
      expect(styleOf(tester, 'two').fontWeight, isNot(FontWeight.bold));
      expect(find.text('•', findRichText: true), findsNothing);
    });

    testWidgets('a screen reader knows the headings', (tester) async {
      final handle = tester.ensureSemantics();
      await show(tester, '# Title\n\nText');
      expect(
        tester.getSemantics(find.text('Title', findRichText: true)),
        matchesSemantics(label: 'Title', isHeader: true),
      );
      handle.dispose();
    });
  });
}
