import 'package:flutter/foundation.dart';

import '../text/script.dart';
import 'text_format.dart';

/// One piece that the voice will play: [Words] or a [Pause].
// "sealed" = only the types in this file exist, so switch must handle all.
sealed class SpeechPart {
  /// Creates a part.
  const SpeechPart();
}

/// Text to speak out loud.
final class Words extends SpeechPart {
  /// Creates a part with words. [script] or [languageTag] chooses the voice.
  const Words(
    this.text, [
    this.script = Script.other,
    this.languageTag,
    this.textBefore = ' ',
    this.formats = const [],
  ]) : isSilent = false;

  /// Creates a part that is on the screen, but the voice does not read it.
  const Words.silent(
    this.text, [
    this.script = Script.other,
    this.languageTag,
    this.textBefore = ' ',
    this.formats = const [],
  ]) : isSilent = true;

  /// The text to speak.
  final String text;

  /// The writing system. It decides which voice speaks this text.
  final Script script;

  /// The exact voice language, for example `ur-PK`. It wins over `VoiceMap`.
  ///
  /// Use it when one page holds Urdu and Arabic: both use the Arabic script.
  final String? languageTag;

  /// The text between the part before and this one: a space, a new line, an
  /// empty line, or nothing.
  ///
  /// The voice does not speak it. It is for drawing: if you join
  /// `textBefore + text` of all [Words], you get the full text back.
  final String textBefore;

  /// Which pieces of [text] are bold, a heading and so on.
  ///
  /// The voice does not use it. It is for drawing.
  final List<FormatRange> formats;

  /// True if the voice does not read this part. See [Words.silent].
  final bool isSilent;

  @override
  bool operator ==(Object other) =>
      other is Words &&
      other.text == text &&
      other.script == script &&
      other.languageTag == languageTag &&
      other.textBefore == textBefore &&
      other.isSilent == isSilent &&
      listEquals(other.formats, formats);

  @override
  int get hashCode => Object.hash(
        text,
        script,
        languageTag,
        textBefore,
        isSilent,
        Object.hashAll(formats),
      );
}

/// Silence for a short time.
final class Pause extends SpeechPart {
  /// Creates a silence of [duration].
  const Pause(this.duration);

  /// How long the silence is.
  final Duration duration;

  @override
  bool operator ==(Object other) =>
      other is Pause && other.duration == duration;

  @override
  int get hashCode => duration.hashCode;
}
