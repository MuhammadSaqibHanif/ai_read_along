import 'package:ai_read_along/src/text/text_cleaner.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const cleaner = TextCleaner();

  test('removes bold stars', () {
    expect(cleaner.clean('This is **very** good'), 'This is very good');
  });
  test('removes header hashes', () {
    expect(cleaner.clean('# Hello'), 'Hello');
  });
  test('keeps link text, drops the URL', () {
    expect(cleaner.clean('See [docs](https://dart.dev) now'), 'See docs now');
  });
}
