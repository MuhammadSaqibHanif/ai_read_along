import 'package:ai_read_along/src/text/sentence_cutter.dart';
import 'package:flutter_test/flutter_test.dart';

// Cuts the text at the ends, so the tests are easy to read.
List<String> cut(String text) {
  final sentences = <String>[];
  var start = 0;
  for (final end in {...const SentenceCutter().ends(text), text.length}) {
    sentences.add(text.substring(start, end).trim());
    start = end;
  }
  return sentences;
}

void main() {
  // Each line: a name, the text, and the sentences we want.
  const cases = <(String, String, List<String>)>[
    ('decimal', 'Pi is 3.14 today. Yes!', ['Pi is 3.14 today.', 'Yes!']),
    (
      'year',
      'It began in 2024. Then it grew.',
      ['It began in 2024.', 'Then it grew.'],
    ),
    ('list number', '1. Buy milk. Go.', ['1. Buy milk.', 'Go.']),
    ('title', 'Dr. Ali came. He sat.', ['Dr. Ali came.', 'He sat.']),
    (
      'e.g.',
      'Use a tool, e.g. Flutter. Ok.',
      ['Use a tool, e.g. Flutter.', 'Ok.'],
    ),
    (
      'name letters',
      'I read J. K. Rowling. Good.',
      ['I read J. K. Rowling.', 'Good.'],
    ),
    (
      'one letter at the end',
      'I like plan B. Then go.',
      ['I like plan B.', 'Then go.'],
    ),
    (
      'No. as an answer',
      'Ready? No. Then wait.',
      ['Ready?', 'No.', 'Then wait.'],
    ),
    ('No. with a number', 'See No. 5 here. Ok.', ['See No. 5 here.', 'Ok.']),
    (
      'small letter next',
      'The U.S. army came. Ok.',
      ['The U.S. army came.', 'Ok.'],
    ),
    ('three dots', 'Wait... what? Ok...', ['Wait... what?', 'Ok...']),
    (
      'quote',
      'He said "Go!" Then he left.',
      ['He said "Go!"', 'Then he left.'],
    ),
    ('web address', 'Open pub.dev now. Ok.', ['Open pub.dev now.', 'Ok.']),
    (
      'Urdu',
      'یہ پہلا جملہ ہے۔ یہ دوسرا ہے۔',
      ['یہ پہلا جملہ ہے۔', 'یہ دوسرا ہے۔'],
    ),
    ('Arabic', 'كيف حالك؟ أنا بخير.', ['كيف حالك؟', 'أنا بخير.']),
    ('Hindi', 'यह एक है। यह दो है।', ['यह एक है।', 'यह दो है।']),
    ('Chinese', '你好。再见！', ['你好。', '再见！']),
    ('no end mark', 'Hello there', ['Hello there']),
  ];

  for (final (name, text, sentences) in cases) {
    test(name, () => expect(cut(text), sentences));
  }

  test('streaming: an end mark at the very end waits', () {
    const cutter = SentenceCutter();
    expect(cutter.ends('Pi is 3.', streaming: true), isEmpty);
    expect(cutter.ends('Pi is 3.'), [8]);
  });
}
