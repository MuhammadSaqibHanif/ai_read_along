import '../text/script.dart';

// One piece of the answer that the voice will play.
// "sealed" = only the types in this file exist, so switch must handle all.
sealed class SpeechPart {
  const SpeechPart();
}

// Text to speak out loud.
final class Words extends SpeechPart {
  const Words(this.text, [this.script = Script.other, this.languageTag]);
  final String text;
  // Which writing system. It decides which voice speaks this text.
  final Script script;
  // The exact voice language, for example "ur-PK". It wins over VoiceMap,
  // so one page can hold Urdu and Arabic (both use the Arabic script).
  final String? languageTag;
}

// Silence for a short time. No voice here.
final class Pause extends SpeechPart {
  const Pause(this.duration);
  final Duration duration;
}
