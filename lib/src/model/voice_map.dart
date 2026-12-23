import '../text/script.dart';

/// Chooses the voice language for each writing system.
///
/// ```dart
/// const VoiceMap(latin: 'en-GB', arabic: 'ur-PK')
/// ```
class VoiceMap {
  /// Creates a map. The defaults are US English and Saudi Arabic.
  const VoiceMap({
    this.latin = 'en-US',
    this.arabic = 'ar-SA',
    this.other = 'en-US',
  });

  /// The voice for Latin letters.
  final String latin;

  /// The voice for Arabic letters. For Urdu use `ur-PK`.
  final String arabic;

  /// The voice for everything else.
  final String other;

  /// The language tag for [script].
  // Switch over an enum: Dart checks that every Script has a case.
  // If we add a new Script later, this code will not compile until
  // we choose its voice here, so no script can be forgotten.
  String tagFor(Script script) => switch (script) {
        Script.latin => latin,
        Script.arabic => arabic,
        Script.other => other,
      };
}
