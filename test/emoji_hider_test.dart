import 'package:ai_read_along/src/text/emoji_hider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every emoji becomes spaces, and the length stays the same', () {
    for (final emoji in [
      '😀', // one simple emoji
      '✅', // only one place in Dart, but also an emoji
      '❤️', // a heart and a sign for "show it in color"
      '👍🏽', // a skin color
      '👨‍👩‍👧', // a family: three people, joined
      '🇵🇰', // a flag: two letters
      '🏴󠁧󠁢󠁥󠁮󠁧󠁿', // the flag of England
      '😀🎉', // two together
    ]) {
      final text = 'Hi $emoji you';
      final hidden = hideEmojis(text);
      expect(hidden.length, text.length, reason: emoji);
      expect(hidden.trim().split(RegExp(r'\s+')), ['Hi', 'you'], reason: emoji);
    }
  });

  test('normal text does not change', () {
    for (final text in [
      '5 * 3 = 15, #1 and 50%',
      'Apple™ © 2026 ®',
      'مرحبا بالعالم ﷺ',
      'क्‍ष नमस्ते', // Hindi can also have the joining sign
      '你好，世界。',
      'a → b, 20 °C, €5',
    ]) {
      expect(hideEmojis(text), text);
    }
  });
}
