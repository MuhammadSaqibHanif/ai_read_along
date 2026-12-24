import 'dart:isolate';

import 'package:meta/meta.dart';

import '../model/speech_part.dart';
import 'letter_count.dart';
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
  List<SpeechPart> segment(String text) =>
      segmentAs(text, japanese: LetterCount.of(text).isJapanese);

  /// Like [segment], when we already know if the text is [japanese].
  @internal
  List<SpeechPart> segmentAs(String text, {required bool japanese}) {
    final parts = <SpeechPart>[];
    for (final part in _splitter.split(text)) {
      switch (part) {
        case Pause():
          parts.add(part); // a pause stays as it is
        case Words(text: final sentence, textBefore: final first):
          // One new Words for each script piece. The spaces around a piece
          // are not spoken: they go to textBefore.
          final pieces = _detector.runs(sentence, japanese: japanese);
          var before = first;
          for (final (script, piece) in pieces) {
            final words = piece.trim();
            if (words.isEmpty) {
              before += piece;
              continue;
            }
            final start = piece.indexOf(words);
            before += piece.substring(0, start);
            parts.add(Words(words, script, null, before));
            before = piece.substring(start + words.length);
          }
      }
    }
    return parts;
  }

  /// Like [segment], but runs in another isolate, so a long text does not
  /// make the screen slow. Not supported on Flutter Web.
  Future<List<SpeechPart>> segmentAsync(String text) {
    return Isolate.run(() => segment(text));
  }
}
