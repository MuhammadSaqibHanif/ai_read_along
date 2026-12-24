import 'letter_count.dart';
import 'script.dart';

/// Finds the writing system of a character or of a whole text.
class ScriptDetector {
  /// Creates a detector.
  const ScriptDetector();

  // (first, last, script): the Unicode numbers of the letters.
  static const _ranges = [
    (0x41, 0x5A, Script.latin), // A-Z
    (0x61, 0x7A, Script.latin), // a-z
    // Letters with accents. 0xD7 and 0xF7 are the signs × and ÷.
    (0xC0, 0xD6, Script.latin),
    (0xD8, 0xF6, Script.latin),
    (0xF8, 0x24F, Script.latin),
    (0x1E00, 0x1EFF, Script.latin), // Vietnamese and others
    (0x0370, 0x03FF, Script.greek),
    (0x1F00, 0x1FFF, Script.greek),
    (0x0400, 0x052F, Script.cyrillic),
    (0x0590, 0x05FF, Script.hebrew),
    (0xFB1D, 0xFB4F, Script.hebrew),
    (0x0600, 0x06FF, Script.arabic), // Arabic and Urdu letters
    (0x0750, 0x077F, Script.arabic), // extra Arabic letters
    (0xFB50, 0xFDFF, Script.arabic), // Arabic forms
    (0xFE70, 0xFEFE, Script.arabic), // Arabic forms
    // 0x964 and 0x965 are the sentence marks । and ॥. Many Indian languages
    // use them, so they belong to no script.
    (0x0900, 0x0963, Script.devanagari),
    (0x0966, 0x097F, Script.devanagari),
    (0x0980, 0x09FF, Script.bengali),
    (0x0A00, 0x0A7F, Script.gurmukhi),
    (0x0A80, 0x0AFF, Script.gujarati),
    (0x0B80, 0x0BFF, Script.tamil),
    (0x0C00, 0x0C7F, Script.telugu),
    (0x0C80, 0x0CFF, Script.kannada),
    (0x0D00, 0x0D7F, Script.malayalam),
    (0x0E01, 0x0E3A, Script.thai), // 0xE3F is the money sign ฿
    (0x0E40, 0x0E5B, Script.thai),
    (0x3005, 0x3007, Script.chinese), // 々 and 〇
    (0x3400, 0x4DBF, Script.chinese),
    (0x4E00, 0x9FFF, Script.chinese),
    (0xF900, 0xFAFF, Script.chinese),
    (0x20000, 0x323AF, Script.chinese), // rare letters
    (0x3041, 0x309F, Script.japanese), // hiragana
    (0x30A1, 0x30FA, Script.japanese), // katakana
    (0x30FC, 0x30FF, Script.japanese),
    (0x31F0, 0x31FF, Script.japanese),
    (0xFF66, 0xFF9F, Script.japanese), // narrow katakana
    (0x1100, 0x11FF, Script.korean),
    (0x3131, 0x318E, Script.korean),
    (0xAC00, 0xD7A3, Script.korean),
  ];

  // Religious signs written as ONE character: ﷺ, ﷻ and ﷽.
  // They are "other", so an English sentence keeps its English voice.
  static const _signs = {0xFDFA, 0xFDFB, 0xFDFD};

  // Two Greek letters together are a word. One alone is a sign: "2πr".
  static final _greekWord = RegExp('[\u0370-\u03FF\u1F00-\u1FFF]{2}');

  /// The script of one character. [rune] is its Unicode number.
  Script ofRune(int rune) {
    if (_signs.contains(rune)) return Script.other;
    for (final (first, last, script) in _ranges) {
      if (rune >= first && rune <= last) return script;
    }
    return Script.other; // space, digit, dot, emoji...
  }

  /// Cuts [text] into pieces. Each piece has one script.
  ///
  /// Chinese and Japanese share many letters. Set [japanese] to say which
  /// language it is. If you do not, the detector looks at the [text].
  List<(Script, String)> runs(String text, {bool? japanese}) {
    final result = <(Script, String)>[];
    Script? current; // script of the piece we are building
    final buffer = StringBuffer();
    final hasGreekWord = _greekWord.hasMatch(text);
    final isJapanese = japanese ?? LetterCount.of(text).isJapanese;

    for (final rune in text.runes) {
      final script = switch (ofRune(rune)) {
        Script.greek when !hasGreekWord => Script.other,
        Script.chinese when isJapanese => Script.japanese,
        final found => found,
      };
      // A new letter system starts: close the old piece.
      // Spaces, digits and dots (other) never start a new piece.
      if (script != Script.other && current != null && script != current) {
        result.add((current, buffer.toString()));
        buffer.clear();
      }
      if (script != Script.other) current = script;
      buffer.writeCharCode(rune);
    }
    if (buffer.isNotEmpty) {
      result.add((current ?? Script.other, buffer.toString()));
    }
    return result;
  }
}
