/// Finds where each sentence ends.
///
/// `TextSplitter` and `SentenceBuffer` both use this one class,
/// so normal text and streamed text are cut by the same rule.
class SentenceCutter {
  /// Creates a cutter.
  const SentenceCutter();

  // A possible end: one or more end marks, then closing quotes or brackets.
  static final _end = RegExp(
    // Chinese and Japanese: no space is needed after the mark.
    r'[。！？]+[”’」』）]*'
    // Other languages: a space or the end of the text must follow.
    r'''|[.!?؟۔।…]+["'”’»)\]]*(?=\s|$)''',
  );

  // A streamed text still has its Markdown signs, for example "**Dr. Ali**".
  // So signs can stand before all of these words.
  static const _wordStart = r'(?<![\p{L}\p{N}.])';
  static const _lineStart = r'(^|\n)[ \t>#*_~\[-]*';

  // "1." at the start of a line is a list number, not a sentence.
  static final _listNumber = RegExp('$_lineStart\\d{1,3}\\.\$');

  // Short words that end with a dot: "Dr. Ali", "e.g. this".
  static final _shortWord = RegExp(
    '$_wordStart(Mr|Mrs|Ms|Dr|Prof|St|vs|e\\.g|i\\.e)\\.\$',
    unicode: true,
  );

  // First letters of a name: "J. K. Rowling", "George W. Bush".
  // The word before must start with a capital, so "plan B." is a real end.
  static final _nameLetter = RegExp(
    '($_lineStart|[A-Z][A-Za-z.]*[ \\t])[A-Z]\\.\$',
  );
  // Two letters in a row are also a name: "by J. K. Rowling".
  static final _oneLetter = RegExp('$_wordStart[A-Z]\\.\$', unicode: true);
  static final _oneLetterNext = RegExp(r'[ \t]+[A-Z]\.');
  static final _maybeLetterNext = RegExp(r'\s+[A-Z]$');
  // One letter, or "U.S.": the next word decides if the sentence ends here.
  static final _unclear = RegExp(
    '($_wordStart[A-Z]|\\.\\p{L})\\.\$',
    unicode: true,
  );

  // "No. 5" and "Vol. 2" are one piece, but "No." alone is a real sentence.
  static final _numberWord = RegExp(
    '$_wordStart(No|Vol|Fig)\\.\$',
    unicode: true,
  );
  static final _numberNext = RegExp(r'[ \t]+\d');

  // A small letter after the dot: the sentence goes on ("the U.S. army").
  static final _smallLetterNext = RegExp(r'[ \t]+[a-z]');

  /// The end position of each complete sentence in [text].
  ///
  /// With [streaming], more text may still come. So an end mark at the very
  /// end of [text] is not used yet ("3." can become "3.14").
  List<int> ends(String text, {bool streaming = false}) {
    final result = <int>[];
    for (final match in _end.allMatches(text)) {
      if (streaming && match.end == text.length) break;
      if (_isRealEnd(text, match, streaming)) result.add(match.end);
    }
    return result;
  }

  bool _isRealEnd(String text, Match match, bool streaming) {
    final mark = match[0]!;
    // Only a dot can be unclear. "!" and "?" always end the sentence.
    if (!mark.startsWith('.') && !mark.startsWith('…')) return true;
    if (_smallLetterNext.matchAsPrefix(text, match.end) != null) return false;
    if (mark != '.') return true;

    // The last few letters are enough to know the word before the dot.
    final from = match.end > 40 ? match.end - 40 : 0;
    final before = text.substring(from, match.end);
    if (_listNumber.hasMatch(before) ||
        _shortWord.hasMatch(before) ||
        _nameLetter.hasMatch(before)) {
      return false;
    }
    // If we cannot see the next word yet, we wait for it.
    final isLast = streaming && text.substring(match.end).trim().isEmpty;
    if (isLast && _unclear.hasMatch(before)) return false;
    if (_oneLetter.hasMatch(before) &&
        (_oneLetterNext.matchAsPrefix(text, match.end) != null ||
            streaming &&
                _maybeLetterNext.matchAsPrefix(text, match.end) != null)) {
      return false;
    }
    if (_numberWord.hasMatch(before)) {
      // Is there a number after "No."?
      if (isLast) return false;
      return _numberNext.matchAsPrefix(text, match.end) == null;
    }
    return true;
  }
}
