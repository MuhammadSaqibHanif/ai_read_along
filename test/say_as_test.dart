import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/text/spoken_text.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

const _rules = [
  SayAs('ﷺ', 'peace be upon him', language: 'en'),
  SayAs('ﷺ', 'صلى الله عليه وسلم', language: 'ar'),
  SayAs('SQL', 'sequel'),
  SayAs('km', 'kilometers'),
  SayAs('AI', 'A I'),
  SayAs('AI API', 'A I, A P I'),
  SayAs('C++', 'C plus plus'),
  SayAs('❤️', 'love'),
  SayAs('数据', 'shu ju'),
];

String _say(String text, {String tag = 'en-US', int from = 0}) =>
    SpokenText.of(text, languageTag: tag, from: from, rules: _rules).text;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('the voice says', () {
    test('another text for a sign, in its own language', () {
      expect(_say('Muhammad ﷺ said'), 'Muhammad peace be upon him said');
      expect(_say('قال محمد ﷺ', tag: 'ar-SA'), 'قال محمد صلى الله عليه وسلم');
      expect(_say('Muhammadﷺ', tag: 'en'), 'Muhammadpeace be upon him');
      expect(_say('Mohammed ﷺ', tag: 'de-DE'), 'Mohammed ﷺ');
    });

    test('only full words', () {
      expect(_say('SQL, MySQL and SQLite'), 'sequel, MySQL and SQLite');
      expect(_say('5km to Rome, not kmx'), '5kilometers to Rome, not kmx');
      expect(_say('sql'), 'sql');
    });

    test('the longest rule, and signs in a rule', () {
      expect(_say('AI API or AI'), 'A I, A P I or A I');
      expect(_say('I use C++.'), 'I use C plus plus.');
    });

    test('an emoji with a rule, but no other emoji', () {
      expect(_say('I ❤️ you 😀!'), 'I love you   !');
    });

    test('words in a language without spaces', () {
      expect(_say('大数据库', tag: 'zh-CN'), '大shu ju库');
      expect(_say('用SQL数据', tag: 'zh-CN'), '用sequelshu ju');
    });

    test('nothing for an empty rule', () {
      const rules = [SayAs('[1]', '')];
      final spoken =
          SpokenText.of('One [1] two', languageTag: 'en-US', rules: rules);
      expect(spoken.text, 'One  two');
      expect(spoken.startOf(5), 8); // "two"
    });

    test('the full word again if we start inside it', () {
      expect(_say('Use SQL now', from: 5), 'sequel now');
      expect(_say('Use SQL now', from: 7), ' now');
    });
  });

  test('every place goes back to the right word', () {
    const shown = 'Use SQL for 5km 😀 with ﷺ today';
    final spoken = SpokenText.of(shown, languageTag: 'en-US', rules: _rules);
    String at(String word) {
      final start = spoken.text.indexOf(word);
      return shown.substring(
        spoken.startOf(start),
        spoken.endOf(start + word.length),
      );
    }

    expect(at('Use'), 'Use');
    expect(at('sequel'), 'SQL');
    expect(at('for'), 'for');
    expect(at('5kilometers'), '5km');
    expect(at('with'), 'with');
    for (final word in ['peace', 'be', 'upon', 'him']) {
      expect(at(word), 'ﷺ');
    }
    expect(at('today'), 'today');
    expect(spoken.endOf(spoken.text.length), shown.length);
  });

  group('AiReadAlong', () {
    late FakeHost host;
    late AiReadAlong readAlong;
    late List<String> words;

    setUp(() {
      host = FakeHost();
      readAlong = AiReadAlong(host: host)..sayAs = _rules;
      words = [];
      readAlong.partRanges.listen((r) {
        final part = readAlong.parts[r.part] as Words;
        words.add(part.text.substring(r.start, r.end));
      });
    });

    // The phone says that it speaks [word] now.
    Future<void> hear(String word) async {
      final start = host.texts.last.indexOf(word);
      readAlong.onWordRange(host.id, start, start + word.length);
      await pumpEventQueue();
    }

    test('highlights the text on the screen', () async {
      unawaited(readAlong.speakMarkdown('**Muhammad** ﷺ was kind.'));
      await pumpEventQueue();
      expect(host.texts, ['Muhammad peace be upon him was kind.']);
      await hear('Muhammad');
      await hear('upon');
      await hear('kind');
      expect(words, ['Muhammad', 'ﷺ', 'kind']);
      expect((readAlong.parts.first as Words).text, 'Muhammad ﷺ was kind.');
    });

    test('pause and resume say the full replacement again', () async {
      unawaited(readAlong.speak('He ﷺ was kind.'));
      await pumpEventQueue();
      await hear('upon');
      await readAlong.pause();
      unawaited(readAlong.resume());
      await pumpEventQueue();
      expect(host.texts.last, 'peace be upon him was kind.');
      await hear('kind');
      expect(words, ['ﷺ', 'kind']);
    });

    test('works when the longer text needs two requests', () async {
      host = FakeHost(max: 20);
      readAlong = AiReadAlong(host: host)..sayAs = _rules;
      readAlong.partRanges.listen((r) {
        final part = readAlong.parts[r.part] as Words;
        words.add(part.text.substring(r.start, r.end));
      });
      unawaited(readAlong.speak('Muhammad ﷺ was kind.'));
      await pumpEventQueue();
      expect(host.texts, ['Muhammad peace be ']);
      readAlong.onDone(host.id);
      await pumpEventQueue();
      expect(host.texts.last, 'upon him was kind.');
      await hear('him');
      await hear('was');
      expect(words, ['ﷺ', 'was']);
    });

    test('works for a stream', () async {
      unawaited(readAlong.speakStream(Stream.value('Learn SQL. Now.')));
      await pumpEventQueue();
      expect(host.texts, ['Learn sequel.']);
    });

    test('a part with only an emoji is read if it has a rule', () async {
      unawaited(readAlong.speakParts(const [Words('❤️'), Words('Hi')]));
      await pumpEventQueue();
      expect(host.texts, ['love']);
    });
  });

  test('two rules are equal if they say the same', () {
    // ignore: prefer_const_constructors
    expect(SayAs('a', 'b'), SayAs('a', 'b'));
    expect(const SayAs('a', 'b'), isNot(const SayAs('a', 'b', language: 'en')));
  });
}
