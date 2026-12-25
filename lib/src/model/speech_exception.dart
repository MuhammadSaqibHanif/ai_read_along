import 'package:flutter/services.dart';

/// Why the voice could not speak.
enum SpeechError {
  /// The phone supports this language, but its voice is not downloaded yet.
  voiceNotInstalled,

  /// The phone has no voice for this language.
  languageNotSupported,

  /// The phone has no speech engine, or the engine did not start.
  engineUnavailable,

  /// The voice needs the internet, but the phone could not reach it.
  noInternet,

  /// Something else has the sound now, for example a phone call. The reading
  /// is paused, so you can call `resume` later.
  audioBusy,

  /// The voice started, but it failed while speaking.
  synthesisFailed,

  /// Any other problem. Read [SpeechException.message].
  unknown,
}

/// Thrown when the phone cannot speak the text.
///
/// ```dart
/// try {
///   await readAlong.speak('سلام', languageTag: 'ur-PK');
/// } on SpeechException catch (e) {
///   if (e.isVoiceMissing) {
///     // Help the user, for example with showMissingVoiceDialog.
///   }
/// }
/// ```
class SpeechException implements Exception {
  /// Creates an exception.
  const SpeechException(this.error, {this.languageTag, this.message});

  /// Turns an error code from Kotlin or Swift into a [SpeechException].
  factory SpeechException.fromPlatform(
    PlatformException e, {
    String? languageTag,
  }) {
    final error = switch (e.code) {
      'voice-not-installed' => SpeechError.voiceNotInstalled,
      'language-not-supported' => SpeechError.languageNotSupported,
      'engine-unavailable' => SpeechError.engineUnavailable,
      'no-internet' => SpeechError.noInternet,
      'audio-busy' => SpeechError.audioBusy,
      'synthesis-failed' => SpeechError.synthesisFailed,
      _ => SpeechError.unknown,
    };
    return SpeechException(error, languageTag: languageTag, message: e.message);
  }

  /// What went wrong.
  final SpeechError error;

  /// True if only this language has a problem: its voice is not on the phone.
  /// Then `showMissingVoiceDialog` can help the user.
  bool get isVoiceMissing => switch (error) {
        SpeechError.voiceNotInstalled ||
        SpeechError.languageNotSupported ||
        SpeechError.noInternet =>
          true,
        _ => false,
      };

  /// The language we asked for, for example `ur-PK`.
  final String? languageTag;

  /// More details from the phone. This text is for developers, not for users.
  final String? message;

  @override
  String toString() =>
      'SpeechException(${error.name}, language: $languageTag, $message)';
}
