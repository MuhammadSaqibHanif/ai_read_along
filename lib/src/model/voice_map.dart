import '../text/script.dart';

// Which voice language to use for each writing system.
class VoiceMap {
  const VoiceMap({
    this.latin = 'en-US',
    this.arabic = 'ar-SA',
    this.other = 'en-US',
  });

  final String latin;
  final String arabic;
  final String other;

  // Switch over an enum: Dart checks that every Script has a case.
  // If we add a new Script later, this code will not compile until
  // we choose its voice here, so no script can be forgotten.
  String tagFor(Script script) => switch (script) {
        Script.latin => latin,
        Script.arabic => arabic,
        Script.other => other,
      };
}
