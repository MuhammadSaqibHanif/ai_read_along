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

  test('3.14 stays in one sentence', () {
    expect(splitter.split('Pi is 3.14 today.').map(describe), [
      'W:Pi is 3.14 today.',
    ]);
  });

  test('list items stay apart', () {
    expect(splitter.split('Buy milk\nCall Ali').map(describe), [
      'W:Buy milk',
      'P:300',
      'W:Call Ali',
    ]);
  });

  test('a line with only signs is not spoken', () {
    expect(splitter.split('One.\n---\nTwo.').map(describe), [
      'W:One.',
      'P:300',
      'W:Two.',
    ]);
  });
}
