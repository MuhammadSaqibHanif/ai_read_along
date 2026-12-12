import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

// Turns a part into a short text, so the tests are easy to read.
// No "default" here: the compiler checks that both types are handled.
String describe(SpeechPart p) => switch (p) {
  Words(:final text) => 'W:$text',
  Pause(:final duration) => 'P:${duration.inMilliseconds}',
};

void main() {
  const splitter = TextSplitter();

  test('empty text gives no parts', () {
    expect(splitter.split(''), isEmpty);
    expect(splitter.split('  \n '), isEmpty);
  });

  test('one sentence gives one Words', () {
    expect(splitter.split('Hello there.').map(describe), ['W:Hello there.']);
  });

  test('two sentences get a short pause', () {
    expect(splitter.split('Hello there. How are you?').map(describe), [
      'W:Hello there.',
      'P:300',
      'W:How are you?',
    ]);
  });

  test('two paragraphs get a long pause', () {
    expect(splitter.split('First.\n\nSecond.').map(describe), [
      'W:First.',
      'P:700',
      'W:Second.',
    ]);
  });

  // Known limit: a dot inside a number cuts the sentence in two.
  // This test shows today's behaviour. We will fix it in Week 2.
  test('known limit: 3.14 is cut at the dot', () {
    expect(splitter.split('Pi is 3.14 today.').map(describe), [
      'W:Pi is 3.',
      'P:300',
      'W:14 today.',
    ]);
  });
}
