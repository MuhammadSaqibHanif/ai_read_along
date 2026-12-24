import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const cleaner = TextCleaner();

  for (final (name, input, output) in [
    ('bold', 'This is **very** good', 'This is very good'),
    (
      'bold and italic',
      '***All*** of __this__ is *so* _good_.',
      'All of this is so good.'
    ),
    ('bold inside Japanese', 'これは**重要**です。*本当*に', 'これは重要です。本当に'),
    ('bold with spaces', '** Note ** this', 'Note this'),
    ('bold over two sentences', '**One. Two.** Three.', 'One. Two. Three.'),
    ('crossed out', 'It is ~~old~~ new, ~5 days', 'It is old new, ~5 days'),
    (
      'times and power',
      '5 * 3, 5*3, 2 ** 3 and 2**3',
      '5 * 3, 5*3, 2 ** 3 and 2**3'
    ),
    ('bold numbers', '**5** and **6**', '5 and 6'),
    ('file names', 'Open my_file_name.dart', 'Open my_file_name.dart'),
    (
      'escaped signs',
      r'Use \*stars\* and \_lines\_',
      'Use *stars* and _lines_'
    ),
    ('header', '# Hello', 'Hello'),
    ('closed header', '## Hello ##', 'Hello'),
    ('old header', 'Hello\n=====\nText', 'Hello\n\nText'),
    ('hashtag', '#flutter is C# free', '#flutter is C# free'),
    ('lists', '- one\n* two\n+ three\n  - four', 'one\ntwo\nthree\nfour'),
    ('number list', '1. one\n2. two', '1. one\n2. two'),
    ('tasks', '- [ ] buy\n- [x] sell\n1. [ ] go', 'buy\nsell\n1. go'),
    ('minus', '-5 degrees and 7 - 2', '-5 degrees and 7 - 2'),
    ('quote', '> One\n>> Two\n> - three', 'One\nTwo\nthree'),
    ('bigger', '5 > 3', '5 > 3'),
    ('ruler', 'One\n\n---\n\n* * *\n\nTwo', 'One\n\n\n\n\n\nTwo'),
    ('link', 'See [docs](https://dart.dev) now', 'See docs now'),
    ('link with brackets', '[A (b)](https://x.org/A_(b) "Title").', 'A (b).'),
    ('code in a link', '[`runApp`](https://x.org)', 'runApp'),
    (
      'numbered link',
      '[docs][1] and list[0][1]\n\n[1]: https://dart.dev',
      'docs and list[0][1]'
    ),
    ('footnote', 'True[^1].\n\n[^1]: Says who.', 'True.\n\nSays who.'),
    ('picture', 'A ![red cat](cat.png) here', 'A red cat here'),
    ('badge', '[![CI](https://a.b/c.svg)](https://a.b)', 'CI'),
    (
      'web address',
      'Go to https://www.dart.dev/a_b?c=1. Or (http://x.org/)!',
      'Go to dart.dev. Or (x.org)!'
    ),
    (
      'address in <>',
      '<https://dart.dev/x> or <me@x.org>',
      'dart.dev or me@x.org'
    ),
    ('address before Chinese', '看https://dart.dev/a。好', '看dart.dev。好'),
    ('line break', 'One<br>two<br/>three', 'One\ntwo\nthree'),
    (
      'inline code',
      'Use `a * b` and `__init__` or ``x`y``',
      'Use a * b and __init__ or x`y'
    ),
    (
      'code block',
      '```dart\n# no header\nfoo(a_, *b);\n\n- c\n```\n**Done**',
      '# no header\nfoo(a_, *b);\n\n- c\nDone'
    ),
    ('other code block', '~~~\n```\n~~~\n*ok*', '```\nok'),
    ('open code block', 'Look:\n```\n*a*', 'Look:\n*a*'),
    (
      'table',
      '| Name | Age |\n|:---|---:|\n| **Ali** | 5 |\n| Sara | |\n\nEnd',
      'Name, Age\nAli, 5\nSara\n\nEnd'
    ),
    ('table without outer lines', 'A | B\n--- | ---\n1 | 2', 'A, B\n1, 2'),
    ('table with sentences', '| It works. | Yes |', 'It works. Yes'),
    ('no table', 'a | b and |x| = 5', 'a | b and |x| = 5'),
    ('icons stay', 'Star \uE000 here', 'Star \uE000 here'),
    ('Urdu', '## سرخی\n- **پہلا** نکتہ', 'سرخی\nپہلا نکتہ'),
  ]) {
    test(name, () => expect(cleaner.clean(input), output));
  }

  test('a long text with many open signs is fast', () {
    final watch = Stopwatch()..start();
    for (final sign in [
      '[',
      '![',
      '*',
      '** ',
      '_',
      '`',
      '|',
      '<',
      '(',
      '[a]('
    ]) {
      cleaner.clean(sign * 5000);
    }
    expect(watch.elapsedMilliseconds, lessThan(5000));
  });

  // The words that a stream reads must be the same as for the full text.
  test('a stream gives the same words as the full text', () async {
    const answer = '# Title\n\n**First. Second.** Then 5 * 3 is 15.\n\n'
        '```python\n# Note one. And two.\nx = a * b\n\ny = __c__\n```\n\n'
        'Wait. - No list here.\n- [ ] A task. With two.\n- Next\n\n'
        '| A | B |\n|---|---|\n| It works. Really | Yes |\n\n'
        '> Quote one. Quote two.\n\nSee https://dart.dev/x. Bye.';
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    for (final size in [1, 7, 1000]) {
      final chunks = StreamController<String>();
      unawaited(readAlong.speakStream(chunks.stream));
      for (var i = 0; i < answer.length; i += size) {
        final end = i + size > answer.length ? answer.length : i + size;
        chunks.add(answer.substring(i, end));
      }
      unawaited(chunks.close());
      await pumpEventQueue(times: 200);
      expect(
        readAlong.parts.whereType<Words>().map((w) => w.text),
        AiReadAlong.partsOf(answer).whereType<Words>().map((w) => w.text),
        reason: 'pieces of $size',
      );
      await readAlong.stop();
    }
  });
}
