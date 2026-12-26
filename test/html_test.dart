import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// The text as the screen shows it.
String _shown(List<SpeechPart> parts) =>
    parts.whereType<Words>().map((w) => w.textBefore + w.text).join().trim();

String _text(String html, {String? hide}) =>
    _shown(AiReadAlong.partsOfHtml(html, hide: hide));

List<String> _formats(String html) => [
      for (final part in AiReadAlong.partsOfHtml(html).whereType<Words>())
        for (final (:start, :end, :format) in part.formats)
          '${format.name}: ${part.text.substring(start, end)}',
    ];

// What the voice reads.
List<String> _read(String html, {String? silent}) => [
      for (final part in AiReadAlong.partsOfHtml(html, silent: silent))
        if (part is Words && !part.isSilent) part.text,
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('The text of a page', () {
    test('has paragraphs and lines', () {
      expect(
        _text('<h1>Title</h1><p>One\n  two.</p>\n<p>Three<br>four.</p>'
            '<div>a</div><div>b</div>x<br><br>y'),
        'Title\n\nOne two.\n\nThree\nfour.\n\na\nb\nx\n\ny',
      );
    });

    test('has pauses between sentences and paragraphs', () {
      expect(AiReadAlong.partsOfHtml('<p>One. Two.</p><p>Three.</p>'), const [
        Words('One.', Script.latin, null, ''),
        Pause(TextSplitter.sentencePause),
        Words('Two.', Script.latin),
        Pause(TextSplitter.paragraphPause),
        Words('Three.', Script.latin, null, '\n\n'),
      ]);
    });

    test('has the real signs', () {
      expect(
        _text(
            'Salt &amp; pepper&nbsp;&lt;3 &#39;yes&#x27; &copy; in\u00ADside'),
        "Salt & pepper <3 'yes' © inside",
      );
    });

    test('keeps Markdown signs, because HTML does not use them', () {
      expect(_text('<p>5 * 3, **a** # `b` [c](d)</p>'),
          '5 * 3, **a** # `b` [c](d)');
    });

    test('has the spaces between words, also with tags', () {
      expect(
          _text('<p> a <b>b</b> c<i> d</i>, <a href="x">e </a> f<b>g</b></p>'),
          'a b c d, e fg');
    });

    test('has lists, also in lists', () {
      expect(
        _text('<ul><li>a</li><li>b<ul><li>c</li></ul></li></ul>'
            '<ol start="3"><li>x</li><li value="9"><p>y</p></li><li>z</li></ol>'),
        'a\nb\nc\n\n3. x\n9. y\n\n10. z',
      );
    });

    test('has a number for an empty list item', () {
      expect(_text('<ol><li></li><li>b</li></ol>'), '1.\n2. b');
    });

    test('has a comma between the cells of a table', () {
      expect(
        _text('<table><tr><th>Day</th><th>Time</th></tr>\n'
            '<tr><td>Monday.</td> <td></td> <td><p>5</p></td></tr></table>End'),
        'Day, Time\nMonday. 5\n\nEnd',
      );
    });

    test('has the blocks of a table that is used for the design', () {
      expect(
        _text('<table><tr><td><h2>Menu</h2><p>a</p></td>'
            '<td><p>b</p><p>c</p></td></tr></table>'),
        'Menu\n\na\n\nb\n\nc',
      );
    });

    test('has no scripts, styles, buttons, hidden text and footnotes', () {
      expect(
        _text('<html><head><title>T</title><style>p{}</style></head><body>'
            '<script>x()</script><!-- no --><p>One<sup><a href="#1">1</a></sup>'
            ' two 10<sup>2</sup></p><button>Buy</button><p hidden>h</p>'
            '<p style="color:red; display: none">d</p>'
            '<ruby>漢<rp>(</rp><rt>kan</rt></ruby></body></html>'),
        'One two 102\n\n漢',
      );
    });

    test('has the text of a picture and short web addresses', () {
      expect(
        _text('<img src="a.png" alt="A cat"><img src="b.png"> '
            'https://www.dart.dev/guides/x.html'),
        'A cat dart.dev',
      );
    });

    test('has the lines of code', () {
      expect(_text('<pre><code>\na = 1;\n\nb  = 2;\n</code></pre>End'),
          'a = 1;\n\nb = 2;\n\nEnd');
    });

    test('is empty for an empty page', () {
      for (final html in ['', '<p></p>', '<ul><li></li></ul>', '<br>']) {
        expect(AiReadAlong.partsOfHtml(html), isEmpty, reason: html);
      }
    });

    test('works with wrong HTML', () {
      expect(_text('<p>a<b>b<p>c</i></div><li>d'), 'ab\n\nc\n\nd');
    });

    test('works with 2,000 elements inside each other', () {
      final html = '${'<div>' * 2000}deep${'</div>' * 2000}';
      expect(_text(html), 'deep');
    });
  });

  test('hide takes elements out', () {
    expect(
      _text('<nav>Menu</nav><p>One <span class="ad big">Buy</span> two.</p>',
          hide: 'nav, .ad'),
      'One two.',
    );
  });

  test('a wrong selector is an error', () {
    expect(
      () => AiReadAlong.partsOfHtml('<p>a</p>', hide: 'p:hover-me'),
      throwsA(anything),
    );
  });

  group('Formats', () {
    test('of words', () {
      expect(
        _formats('a <strong>b <em>c</em></strong> <del>d</del> '
            '<code>e</code><b> <b>f</b></b>'),
        ['bold: b c', 'italic: c', 'strikethrough: d', 'code: e', 'bold: f'],
      );
    });

    test('of headings, lists and code', () {
      expect(
        _formats('<h1>A</h1><h6>B</h6><ul><li>c<br>d</li><li><p>e</p></li></ul>'
            '<ol><li><b>f</b></li></ol><pre><code>g\nh</code></pre>'),
        [
          'heading1: A',
          'heading6: B',
          'listItem: c',
          'listItem: e',
          'bold: f',
          'code: g',
          'code: h',
        ],
      );
    });

    test('of more sentences', () {
      expect(_formats('<b><p>One. Two.</p>Three</b> four'),
          ['bold: One.', 'bold: Two.', 'bold: Three']);
    });
  });

  group('silent', () {
    test('text is on the screen, but the voice does not read it', () {
      const html = '<p>He said <span class="ar">مرحبا</span> to all.</p>'
          '<p class="ar">أهلا</p><p>End <i aria-hidden="true">x</i></p>';
      expect(_read(html, silent: '.ar'), ['He said', 'to all.', 'End']);
      expect(_shown(AiReadAlong.partsOfHtml(html, silent: '.ar')),
          'He said مرحبا to all.\n\nأهلا\n\nEnd x');
    });

    test('works inside a sentence with the same letters', () {
      const html = '<p>یہ <span class="ar">بسم الله</span> <b>ہے</b>'
          '<span class="ar">الله</span>۔ اور</p>';
      expect(_read(html, silent: '.ar'), ['یہ', 'ہے', 'اور']);
      expect(_shown(AiReadAlong.partsOfHtml(html, silent: '.ar')),
          'یہ بسم الله ہےالله۔ اور');
      expect(
        [
          for (final w in AiReadAlong.partsOfHtml(html, silent: '.ar')
              .whereType<Words>())
            for (final f in w.formats) w.text.substring(f.start, f.end),
        ],
        ['ہے'],
      );
    });

    test('works for more sentences, and for elements in elements', () {
      const html = '<div class="a">One. <b class="a">Two.</b> Three.</div>'
          'Four.';
      expect(_read(html, silent: '.a'), ['Four.']);
    });

    test('is not spoken, and nextSentence jumps over it', () async {
      final host = FakeHost();
      final reader = AiReadAlong(host: host);
      final parts = AiReadAlong.partsOfHtml(
        '<p>One.</p><p class="ar">Two.</p><p>Three.</p>',
        silent: '.ar',
      );
      final reading = reader.speakParts(parts);
      await pumpEventQueue();
      expect(host.spoken.last.text, 'One.');
      reader.nextSentence().ignore();
      await pumpEventQueue();
      expect(host.spoken.last.text, 'Three.');
      expect(host.spoken, hasLength(2));
      await reader.stop();
      await reading;
      await reader.dispose();
    });

    test('parts are not equal to parts with a voice', () {
      expect(const Words.silent('a'), isNot(const Words('a')));
      expect(const Words.silent('a'), const Words.silent('a'));
    });
  });

  testWidgets('ReadAlongText shows the page', (tester) async {
    final reader = AiReadAlong(host: FakeHost());
    addTearDown(reader.dispose);
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: SingleChildScrollView(
          child: ReadAlongText(
            readAlong: reader,
            parts: AiReadAlong.partsOfHtml(
              '<h1>Title</h1><p>One &amp; two</p><ul><li>item</li></ul>',
            ),
          ),
        ),
      ),
    );
    expect(find.text('Title', findRichText: true), findsOneWidget);
    expect(find.text('One & two', findRichText: true), findsOneWidget);
    expect(find.text('•', findRichText: true), findsOneWidget);
  });
}
