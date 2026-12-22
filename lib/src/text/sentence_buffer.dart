// Collects streamed text chunks and gives back only COMPLETE sentences.
// AI answers arrive in small pieces like "Hello wor" + "ld. How a" + "re you?".
class SentenceBuffer {
  final _buffer = StringBuffer();

  // A sentence ends at ! ? or ؟ (Arabic question mark) before a space,
  // at a . before a space (but not after a digit, so "1." and "3.14" are safe),
  // or at an empty line (a new paragraph).
  static final _end = RegExp(r'[!?؟]+(?=\s)|(?<!\d)\.+(?=\s)|\n\s*\n');

  // Adds a chunk. Returns the sentences that are complete now.
  List<String> add(String chunk) {
    _buffer.write(chunk);
    final text = _buffer.toString();
    final sentences = <String>[];
    var start = 0;
    for (final match in _end.allMatches(text)) {
      final sentence = text.substring(start, match.end).trim();
      if (sentence.isNotEmpty) sentences.add(sentence);
      start = match.end;
    }
    // Keep the unfinished rest for the next chunk.
    _buffer
      ..clear()
      ..write(text.substring(start));
    return sentences;
  }

  // Call when the stream is over. Returns the last unfinished text.
  String flush() {
    final rest = _buffer.toString().trim();
    _buffer.clear();
    return rest;
  }
}
