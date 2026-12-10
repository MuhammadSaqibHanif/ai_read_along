import '../model/speech_part.dart';

// Cuts clean text into a list of Words and Pause parts.
class TextSplitter {
  const TextSplitter();

  // Pause after each sentence / after each paragraph.
  static const sentencePause = Duration(milliseconds: 300);
  static const paragraphPause = Duration(milliseconds: 700);

  // One sentence = letters up to . ! or ? (or end of the line)
  static final _sentence = RegExp(r'[^.!?\n]+[.!?]*');

  List<SpeechPart> split(String text) {
    // 1. Cut the text into paragraphs (a blank line between them).
    // 2. Cut each paragraph into sentences.
    // 3. Put a Pause between sentences and between paragraphs.
    final parts = <SpeechPart>[];
    final paragraphs = text.split(RegExp(r'\n\s*\n'));

    for (final paragraph in paragraphs) {
      final sentences = _sentence
          .allMatches(paragraph)
          .map((m) => m.group(0)!.trim())
          .where((s) => s.isNotEmpty)
          .toList();
      if (sentences.isEmpty) continue;

      if (parts.isNotEmpty) parts.add(const Pause(paragraphPause));
      for (var i = 0; i < sentences.length; i++) {
        if (i > 0) parts.add(const Pause(sentencePause));
        parts.add(Words(sentences[i]));
      }
    }
    return parts;
  }
}
