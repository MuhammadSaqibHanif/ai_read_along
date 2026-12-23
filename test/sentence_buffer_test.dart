import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a sentence split in the middle waits for the next chunk', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('Hello wor'), isEmpty);
    expect(buffer.add('ld. How'), ['Hello world.']);
    expect(buffer.flush(), 'How');
  });

  test('many sentences in one chunk', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('One. Two! Three? '), ['One.', 'Two!', 'Three?']);
  });

  test('a dot at the very end waits, because more text may follow', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('Done.'), isEmpty);
    expect(buffer.add(' Next'), ['Done.']);
  });

  test('a year can end a sentence', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('It began in 2024. Then it grew. '), [
      'It began in 2024.',
      'Then it grew.',
    ]);
  });

  test('a list number waits for its text', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('1. '), isEmpty);
    expect(buffer.add('Buy milk. '), ['1. Buy milk.']);
  });

  test('"No." waits, because a number may follow', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('No. '), isEmpty);
    expect(buffer.add('5 is open. '), ['No. 5 is open.']);
    expect(buffer.add('No. Then'), ['No.']);
  });

  test('a decimal number stays in one piece', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('Pi is 3.14 ok. '), ['Pi is 3.14 ok.']);
  });

  test('an empty line ends a paragraph', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('Title\n\nBody text. '), ['Title', 'Body text.']);
  });

  test('the Arabic question mark ends a sentence', () {
    final buffer = SentenceBuffer();
    expect(buffer.add('كيف حالك؟ جيد. '), ['كيف حالك؟', 'جيد.']);
  });

  test('flush returns the rest once and then nothing', () {
    final buffer = SentenceBuffer();
    buffer.add('Rest');
    expect(buffer.flush(), 'Rest');
    expect(buffer.flush(), '');
  });
}
