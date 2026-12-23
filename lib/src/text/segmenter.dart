import 'dart:isolate';

import '../model/speech_part.dart';
import 'script_detector.dart';
import 'text_splitter.dart';

/// Cuts clean text into parts that are ready to speak.
///
/// First it cuts the text into sentences, then it cuts each sentence by
/// writing system, so every part can get its own voice.
class Segmenter {
  /// Creates a segmenter.
  const Segmenter();

  static const _splitter = TextSplitter();
  static const _detector = ScriptDetector();

  /// Cuts [text] into [Words] and [Pause] parts.
  List<SpeechPart> segment(String text) {
    return [
      for (final part in _splitter.split(text))
        ...switch (part) {
          // A pause stays as it is.
          Pause() => [part],
          // Words: one new Words for each script piece.
          Words(text: final sentence) => [
              for (final (script, piece) in _detector.runs(sentence))
                if (piece.trim().isNotEmpty) Words(piece.trim(), script),
            ],
        },
    ];
  }

  /// Like [segment], but runs in another isolate, so a long text does not
  /// make the screen slow. Not supported on Flutter Web.
  Future<List<SpeechPart>> segmentAsync(String text) {
    return Isolate.run(() => segment(text));
  }
}
