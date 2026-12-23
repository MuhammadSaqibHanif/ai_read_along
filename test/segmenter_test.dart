import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

// Shows script too. No default: the compiler checks all cases.
String describe(SpeechPart p) => switch (p) {
      Words(:final text, :final script) => 'W:${script.name}:$text',
      Pause(:final duration) => 'P:${duration.inMilliseconds}',
    };

void main() {
  const segmenter = Segmenter();

  test('English sentence is one latin Words', () {
    expect(segmenter.segment('Hello there.').map(describe), [
      'W:latin:Hello there.',
    ]);
  });

  test('Sentence contains three words, latin, arabic, latin', () {
    expect(segmenter.segment('Say مرحبا now.').map(describe), [
      'W:latin:Say',
      'W:arabic:مرحبا',
      'W:latin:now.',
    ]);
  });

  test('Sentence contains two parts first latin then arabic', () {
    expect(segmenter.segment('Hello there. مرحبا بك.').map(describe), [
      'W:latin:Hello there.',
      'P:300',
      'W:arabic:مرحبا بك.',
    ]);
  });

  test('segmentAsync gives the same result as segment', () async {
    const text = 'Say مرحبا now.';

    final normal = segmenter.segment(text);
    final asyncResult = await segmenter.segmentAsync(text);

    expect(asyncResult.map(describe), normal.map(describe));
  });

  test('segmentAsync works with a very long text', () async {
    final text = 'Hello there. ' * 2000;

    final parts = await segmenter.segmentAsync(text);

    expect(describe(parts.first), 'W:latin:Hello there.');

    expect(parts.length, greaterThan(1000));
  });
}
