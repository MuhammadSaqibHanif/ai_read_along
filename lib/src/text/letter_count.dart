/// Tells Japanese and Chinese apart: both use kanji, only Japanese has kana.
class LetterCount {
  /// Creates a count.
  const LetterCount([this.kana = 0, this.kanji = 0]);

  /// Counts the letters in [text].
  factory LetterCount.of(String text) => LetterCount(
        _kana.allMatches(text).length,
        _kanji.allMatches(text).length,
      );

  static final _kana = RegExp('[\u3041-\u309F\u30A1-\u30FA\u30FC-\u30FF]');
  static final _kanji = RegExp('[\u3400-\u4DBF\u4E00-\u9FFF]');

  /// Letters that only Japanese has.
  final int kana;

  /// Letters that Chinese and Japanese share.
  final int kanji;

  /// A Japanese text is full of kana. A Chinese text has them only when it
  /// quotes a Japanese word, so a few are not enough.
  bool get isJapanese => kana > 0 && kana * 10 >= kanji;

  /// Both counts together.
  LetterCount operator +(LetterCount other) =>
      LetterCount(kana + other.kana, kanji + other.kanji);
}
