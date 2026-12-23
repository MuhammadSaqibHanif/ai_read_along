import 'package:meta/meta.dart';

import 'sentence_cutter.dart';

/// Collects streamed text and gives back only complete sentences.
///
/// AI answers arrive in small pieces, like `Hello wor` + `ld. How a` +
/// `re you?`.
class SentenceBuffer {
  /// Creates an empty buffer.
  SentenceBuffer();

  final _buffer = StringBuffer();

  // SentenceCutter knows where a sentence ends.
  // An empty line (a new paragraph) also ends it.
  static const _cutter = SentenceCutter();
  static final _emptyLine = RegExp(r'\n\s*\n');

  /// Adds a [chunk]. Returns the sentences that are complete now.
  List<String> add(String chunk) => [
        for (final piece in addRaw(chunk))
          if (piece.trim().isNotEmpty) piece.trim(),
      ];

  /// Like [add], but keeps the spaces and new lines around each sentence.
  @internal
  List<String> addRaw(String chunk) {
    _buffer.write(chunk);
    final text = _buffer.toString();
    final sentences = <String>[];
    var start = 0;
    // A Set removes doubles, and sort puts all the ends in reading order.
    final ends = {
      ..._cutter.ends(text, streaming: true),
      for (final match in _emptyLine.allMatches(text)) match.end,
    }.toList()
      ..sort();
    for (final end in ends) {
      sentences.add(text.substring(start, end));
      start = end;
    }
    // Keep the unfinished rest for the next chunk.
    _buffer
      ..clear()
      ..write(text.substring(start));
    return sentences;
  }

  /// Call this when the stream is over. Returns the last unfinished text.
  String flush() => flushRaw().trim();

  /// Like [flush], but keeps the spaces and new lines.
  @internal
  String flushRaw() {
    final rest = _buffer.toString();
    _buffer.clear();
    return rest;
  }
}
