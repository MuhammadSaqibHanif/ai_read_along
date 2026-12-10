// One piece of the answer that the voice will play.
// "sealed" = only the types in this file exist, so switch must handle all.
sealed class SpeechPart {
  const SpeechPart();
}

// Text to speak out loud.
final class Words extends SpeechPart {
  const Words(this.text);
  final String text;
}

// Silence for a short time. No voice here.
final class Pause extends SpeechPart {
  const Pause(this.duration);
  final Duration duration;
}
