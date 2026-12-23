import 'script.dart';

/// Finds the writing system of a character or of a whole text.
class ScriptDetector {
  /// Creates a detector.
  const ScriptDetector();

  // A range is (first, last) code point. A record of 2 numbers.
  static const _arabic = [
    (0x0600, 0x06FF), // Arabic and Urdu letters
    (0x0750, 0x077F), // extra Arabic letters
    (0xFB50, 0xFDFF), // Arabic forms
    (0xFE70, 0xFEFF), // Arabic forms
  ];
  static const _latin = [
    (0x41, 0x5A), // A-Z
    (0x61, 0x7A), // a-z
    (0xC0, 0x24F), // letters with accents
  ];

  bool _inRanges(int rune, List<(int, int)> ranges) =>
      ranges.any((r) => rune >= r.$1 && rune <= r.$2);

  // Religious signs written as ONE character: ﷺ, ﷻ and ﷽.
  // They are "other", so an English sentence keeps its English voice.
  static const _signs = {0xFDFA, 0xFDFB, 0xFDFD};

  /// The script of one character. [rune] is its Unicode number.
  Script ofRune(int rune) {
    if (_signs.contains(rune)) return Script.other;
    if (_inRanges(rune, _arabic)) return Script.arabic;
    if (_inRanges(rune, _latin)) return Script.latin;
    return Script.other; // space, digit, dot, emoji...
  }

  /// Cuts [text] into pieces. Each piece has one script.
  List<(Script, String)> runs(String text) {
    final result = <(Script, String)>[];
    Script? current; // script of the piece we are building
    final buffer = StringBuffer();

    for (final rune in text.runes) {
      final script = ofRune(rune);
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
