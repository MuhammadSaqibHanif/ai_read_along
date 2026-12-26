import '../model/say_as.dart';
import 'emoji_hider.dart';

/// The text that the voice gets, and where each piece of it is on the screen.
///
/// The voice does not say emojis, and it can say something else than the text:
/// "peace be upon him" for ﷺ. Then the word positions of the phone do not fit
/// the text on the screen. [startOf] and [endOf] bring them back.
class SpokenText {
  const SpokenText._(this.text, this._pieces, this._end);

  /// Nothing to say.
  static const empty = SpokenText._('', [], 0);

  /// Prepares [shown] for a voice in [languageTag], from the place [from].
  factory SpokenText.of(
    String shown, {
    required String languageTag,
    int from = 0,
    List<SayAs> rules = const [],
  }) {
    final hidden = hideEmojis(shown); // has the same length
    final spoken = StringBuffer();
    final pieces = <_Piece>[];

    void add(int start, int end, [String? other]) {
      final text = other ?? hidden.substring(start, end);
      if (text.isEmpty) return;
      pieces.add(
        (
          at: spoken.length,
          length: text.length,
          start: start,
          end: end,
          isOther: other != null,
        ),
      );
      spoken.write(text);
    }

    var done = from;
    final own = {
      for (final rule in rules)
        if (rule.text.isNotEmpty && _isFor(rule, languageTag))
          rule.text: rule.spoken,
    };
    if (own.isNotEmpty) {
      for (final match in _find(own.keys).allMatches(shown)) {
        if (match.end <= from) continue;
        // The place can be inside a replaced word. Then say all of it again.
        final start = match.start < from ? match.start : done;
        add(start, match.start);
        add(match.start, match.end, own[match[0]]);
        done = match.end;
      }
    }
    add(done, shown.length);
    return SpokenText._(spoken.toString(), pieces, shown.length);
  }

  /// What the voice says.
  final String text;

  final List<_Piece> _pieces;
  final int _end; // the end of the text on the screen

  /// The place on the screen for a word that starts at [place] in [text].
  int startOf(int place) {
    for (final p in _pieces) {
      if (place < p.at + p.length) {
        return p.isOther ? p.start : p.start + place - p.at;
      }
    }
    return _end + place - text.length;
  }

  /// The place on the screen for a word that ends at [place] in [text].
  int endOf(int place) {
    for (final p in _pieces) {
      if (place <= p.at + p.length) {
        return p.isOther ? p.end : p.start + place - p.at;
      }
    }
    return _end + place - text.length;
  }

  static bool _isFor(SayAs rule, String languageTag) {
    final language = rule.language?.toLowerCase();
    final tag = languageTag.toLowerCase();
    return language == null || tag == language || tag.startsWith('$language-');
  }

  // Finds all [texts]. The longest one wins: "AI API" before "AI".
  static RegExp _find(Iterable<String> texts) {
    final sorted = texts.toList()..sort((a, b) => b.length - a.length);
    final pattern = sorted.map(_fullWord).join('|');
    // Most texts use the same rules, so keep the last one.
    if (_last.pattern == pattern) return _last;
    return _last = RegExp(pattern, unicode: true);
  }

  static RegExp _last = RegExp('');

  // Chinese, Japanese and Thai have no spaces between words. The signs like ﷺ
  // can also stand directly after a name.
  static const _noSpaces = r'[\p{Script=Han}\p{Script=Hiragana}'
      r'\p{Script=Katakana}\p{Script=Thai}\u{FDF0}-\u{FDFF}]';
  static const _letter = '(?!$_noSpaces)[\\p{L}\\p{M}]';
  static const _digit = r'\p{N}';
  static final _isLetter = RegExp(_letter, unicode: true);
  static final _isDigit = RegExp(_digit, unicode: true);

  // "SQL" must not match in "MySQL" or "SQLite", but "km" matches in "5km".
  static String _fullWord(String text) {
    final first = String.fromCharCode(text.runes.first);
    final last = String.fromCharCode(text.runes.last);
    final before = _isLetter.hasMatch(first)
        ? '(?<!$_letter)'
        : _isDigit.hasMatch(first)
            ? '(?<!$_digit)'
            : '';
    final after = _isLetter.hasMatch(last) || _isDigit.hasMatch(last)
        ? '(?!$_letter|$_digit)'
        : '';
    return '$before${RegExp.escape(text)}$after';
  }
}

// [at] and [length] are a place in the spoken text, [start] and [end] a place
// on the screen. [isOther] = the voice says something else here.
typedef _Piece = ({int at, int length, int start, int end, bool isOther});
