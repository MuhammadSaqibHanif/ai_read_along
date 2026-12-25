import 'package:flutter/foundation.dart';

import '../model/speech_exception.dart';

/// Waits for [reading], and gives a [SpeechException] to [onError].
///
/// Without [onError], the error goes at least to the debug console. [action]
/// says there what the user did, for example "while reading from a word".
Future<void> handleSpeechErrors(
  Future<void> reading, {
  required void Function(SpeechException error)? onError,
  required String action,
}) async {
  try {
    await reading;
  } on SpeechException catch (error, stack) {
    if (onError != null) {
      onError(error);
      return;
    }
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ai_read_along',
        context: ErrorDescription(action),
      ),
    );
  }
}
