import '../text/script.dart';

/// Chooses the voice language for each writing system.
///
/// ```dart
/// const VoiceMap(latin: 'en-GB', arabic: 'ur-PK')
/// ```
class VoiceMap {
  /// Creates a map. Every writing system has a default voice, so set only
  /// the ones that you want to change.
  const VoiceMap({
    this.latin = 'en-US',
    this.arabic = 'ar-SA',
    this.cyrillic = 'ru-RU',
    this.greek = 'el-GR',
    this.hebrew = 'he-IL',
    this.devanagari = 'hi-IN',
    this.bengali = 'bn-IN',
    this.gurmukhi = 'pa-IN',
    this.gujarati = 'gu-IN',
    this.tamil = 'ta-IN',
    this.telugu = 'te-IN',
    this.kannada = 'kn-IN',
    this.malayalam = 'ml-IN',
    this.thai = 'th-TH',
    this.chinese = 'zh-CN',
    this.japanese = 'ja-JP',
    this.korean = 'ko-KR',
    this.other = 'en-US',
    this.skip = const {},
    this.skipMissingVoices = false,
  });

  /// The voice for Latin letters.
  final String latin;

  /// The voice for Arabic letters. For Urdu use `ur-PK`.
  final String arabic;

  /// The voice for Cyrillic letters. For Ukrainian use `uk-UA`.
  final String cyrillic;

  /// The voice for Greek.
  final String greek;

  /// The voice for Hebrew.
  final String hebrew;

  /// The voice for Hindi letters. For Marathi use `mr-IN`, for Nepali `ne-NP`.
  final String devanagari;

  /// The voice for Bengali. For Bangladesh use `bn-BD`.
  final String bengali;

  /// The voice for Punjabi.
  final String gurmukhi;

  /// The voice for Gujarati.
  final String gujarati;

  /// The voice for Tamil.
  final String tamil;

  /// The voice for Telugu.
  final String telugu;

  /// The voice for Kannada.
  final String kannada;

  /// The voice for Malayalam.
  final String malayalam;

  /// The voice for Thai.
  final String thai;

  /// The voice for Chinese. For Taiwan use `zh-TW`, for Hong Kong `zh-HK`.
  final String chinese;

  /// The voice for Japanese.
  final String japanese;

  /// The voice for Korean.
  final String korean;

  /// The voice for everything else.
  final String other;

  /// The scripts that the voice does not read. The text is still shown.
  ///
  /// For example, a phone voice should not read Quran verses:
  ///
  /// ```dart
  /// const VoiceMap(skip: {Script.arabic})
  /// ```
  ///
  /// Urdu has Arabic letters too, so this also skips Urdu. To read an Urdu
  /// part, give it its own language: `Words(text, Script.arabic, 'ur-PK')`.
  /// A part with its own language is always read.
  final Set<Script> skip;

  /// What to do when the phone cannot speak one of the languages.
  ///
  /// With false, reading stops with a `SpeechException`, so the app can help
  /// the user to get the voice. With true, the voice goes on with the next
  /// part. This is good for AI answers: one Thai word does not stop the
  /// whole answer.
  ///
  /// If the phone cannot speak any part, you always get the exception.
  final bool skipMissingVoices;

  /// The language tag for [script].
  // Switch over an enum: Dart checks that every Script has a case.
  // If we add a new Script later, this code will not compile until
  // we choose its voice here, so no script can be forgotten.
  String tagFor(Script script) => switch (script) {
        Script.latin => latin,
        Script.arabic => arabic,
        Script.cyrillic => cyrillic,
        Script.greek => greek,
        Script.hebrew => hebrew,
        Script.devanagari => devanagari,
        Script.bengali => bengali,
        Script.gurmukhi => gurmukhi,
        Script.gujarati => gujarati,
        Script.tamil => tamil,
        Script.telugu => telugu,
        Script.kannada => kannada,
        Script.malayalam => malayalam,
        Script.thai => thai,
        Script.chinese => chinese,
        Script.japanese => japanese,
        Script.korean => korean,
        Script.other => other,
      };
}
