/// A writing system. Each one can have its own voice.
enum Script {
  /// English, French, Turkish and other languages with Latin letters.
  latin,

  /// Arabic, Urdu, Persian and other languages with Arabic letters.
  arabic,

  /// Russian, Ukrainian, Bulgarian and other languages with Cyrillic letters.
  cyrillic,

  /// Greek. One single letter, like the π in "2πr", is [other].
  greek,

  /// Hebrew.
  hebrew,

  /// Hindi, Marathi and Nepali.
  devanagari,

  /// Bengali (Bangla) and Assamese.
  bengali,

  /// Punjabi, as it is written in India.
  gurmukhi,

  /// Gujarati.
  gujarati,

  /// Tamil.
  tamil,

  /// Telugu.
  telugu,

  /// Kannada.
  kannada,

  /// Malayalam.
  malayalam,

  /// Thai.
  thai,

  /// Chinese. In a Japanese text these letters are [japanese].
  chinese,

  /// Japanese: hiragana, katakana, and the kanji around them.
  japanese,

  /// Korean.
  korean,

  /// Everything else: numbers, signs, and other writing systems.
  other,
}
