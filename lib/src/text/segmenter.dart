import 'dart:isolate';

import '../model/speech_part.dart';
import 'script_detector.dart';
import 'text_splitter.dart';

// Step 1: cut into sentences (TextSplitter).
// Step 2: cut each sentence by writing system (ScriptDetector).
class Segmenter {
  const Segmenter();

  static const _splitter = TextSplitter();
  static const _detector = ScriptDetector();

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

  // Same working like segment(), but runs in a separate thread, good for heavy tasks.
  // Not supported on Flutter Web.
  Future<List<SpeechPart>> segmentAsync(String text) {
    return Isolate.run(() => segment(text));
  }
}
