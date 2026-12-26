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

  // Never cut inside a link or inside code: "[What is it? A guide](…)". The
  // sign that closes it must be on the same line.
  static final _openLink = RegExp(r'\[[^\[\]\n]*$');
  static final _linkEnd = RegExp(r'[^\[\]\n]*(\](\(|\[|$)|$)');
  static final _openCode = RegExp(r'^[^`\n]*(`[^`\n]*`[^`\n]*)*`[^`\n]*$');
  static final _codeEnd = RegExp(r'[^`\n]*(`|$)');

  // A new line also ends a sentence, for example in a list without dots. We
  // wait until the next line has started, because it can be an empty line.
  static final _newLine = RegExp(r'\n(?=[ \t]*\S)');
  // A table: "| No. | Name |". The line below it can start with "|---".
  static final _tableRow = RegExp(r'^[ \t]*\|');
  static final _maybeRuler = RegExp(r'[ \t|:-]*($|\n)');

  /// Adds a [chunk]. Returns the sentences that are complete now.
  List<String> add(String chunk) => [
        for (final piece in addRaw(chunk))
          if (piece.trim().isNotEmpty) piece.trim(),
      ];

  /// Like [add], but keeps the spaces and new lines around each sentence.
  @internal
  List<String> addRaw(String chunk) {
    _buffer.write(chunk);
    // Some texts have "\r\n" at the end of a line.
    final text = _buffer.toString().replaceAll('\r\n', '\n');
    final sentences = <String>[];
    var start = 0;
    // A Set removes doubles, and sort puts all the ends in reading order.
    final ends = {
      for (final end in _cutter.ends(text, streaming: true))
        if (!_isInside(text, end)) end,
      for (final match in _emptyLine.allMatches(text)) match.end,
      for (final match in _newLine.allMatches(text))
        if (!_isTableHead(text, match)) match.end,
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

  static bool _isInside(String text, int end) {
    final line = text.substring(text.lastIndexOf('\n', end - 1) + 1, end);
    return _tableRow.hasMatch(line) ||
        _openLink.hasMatch(line) && _linkEnd.matchAsPrefix(text, end) != null ||
        _openCode.hasMatch(line) && _codeEnd.matchAsPrefix(text, end) != null;
  }

  // True if the table line that ends here needs the line below it.
  static bool _isTableHead(String text, Match newLine) {
    final start = newLine.start;
    final lineStart = start == 0 ? 0 : text.lastIndexOf('\n', start - 1) + 1;
    return text.substring(lineStart, start).contains('|') &&
        _maybeRuler.matchAsPrefix(text, newLine.end) != null;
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
