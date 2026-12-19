import 'dart:io';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('real AI answer: cleaner and segmenter work together', () {
    final raw = File('test/fixtures/ai_answer.md').readAsStringSync();

    final clean = const TextCleaner().clean(raw);
    final parts = const Segmenter().segment(clean);

    // The cleaner removed the Markdown symbols.
    expect(clean, isNot(contains('**')));
    expect(clean, isNot(contains('#')));
    expect(clean, isNot(contains('](')));
    // The segmenter found the Arabic part.
    expect(
      parts.whereType<Words>().any((w) => w.script == Script.arabic),
      isTrue,
    );
  });
}
