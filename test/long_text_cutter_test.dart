import 'package:ai_read_along/src/text/long_text_cutter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  // Cuts the text and gives back the pieces as text.
  List<String> cut(String text, int max) => [
        for (final p in cutLongText(text, max)) text.substring(p.start, p.end),
      ];

  test('short text stays in one piece', () {
    expect(cut('Hello', 10), ['Hello']);
    expect(cut('HelloWorld', 10), ['HelloWorld']); // exactly the limit
    expect(cut('', 10), isEmpty);
  });

  test('long text is cut at a space', () {
    expect(cut('Hello big wide world', 10), ['Hello big ', 'wide world']);
  });

  test('a space is better than a comma, so numbers stay whole', () {
    expect(cut('It has 10,000 stars', 11), ['It has ', '10,000 ', 'stars']);
  });

  test('without spaces it cuts after a comma', () {
    expect(cut('你好世界，今天很好', 6), ['你好世界，', '今天很好']);
  });

  test('an emoji is never cut in the middle', () {
    final pieces = cut('ab😀😀😀', 5);
    expect(pieces, ['ab😀', '😀😀']);
  });
}
