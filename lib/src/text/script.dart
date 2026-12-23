/// A writing system. Each one can have its own voice.
enum Script {
  /// English, French, Turkish and other languages with Latin letters.
  latin,

  /// Arabic, Urdu, Persian and other languages with Arabic letters.
  arabic,

  /// Everything else: numbers, signs, and other writing systems.
  other,
}
