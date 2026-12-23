import '../text/script.dart';

/// One piece that the voice will play: [Words] or a [Pause].
// "sealed" = only the types in this file exist, so switch must handle all.
sealed class SpeechPart {
  /// Creates a part.
  const SpeechPart();
}

/// Text to speak out loud.
final class Words extends SpeechPart {
  /// Creates a part with words. [script] or [languageTag] chooses the voice.
  const Words(this.text, [this.script = Script.other, this.languageTag]);

  /// The text to speak.
  final String text;

  /// The writing system. It decides which voice speaks this text.
  final Script script;

  /// The exact voice language, for example `ur-PK`. It wins over `VoiceMap`.
  ///
  /// Use it when one page holds Urdu and Arabic: both use the Arabic script.
  final String? languageTag;
}

/// Silence for a short time.
final class Pause extends SpeechPart {
  /// Creates a silence of [duration].
  const Pause(this.duration);

  /// How long the silence is.
  final Duration duration;
}
