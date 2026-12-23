import '../model/speech_part.dart';
import 'script.dart';
import 'sentence_cutter.dart';

/// Cuts clean text into sentences, with a pause between them.
class TextSplitter {
  /// Creates a splitter.
  const TextSplitter();

  /// The silence between two sentences.
  static const sentencePause = Duration(milliseconds: 300);

  /// The silence between two paragraphs.
  static const paragraphPause = Duration(milliseconds: 700);

  static const _cutter = SentenceCutter();

  // Only signs and spaces, like "---" or "...": there is nothing to say.
  static final _onlySigns = RegExp(r'^[\s\p{P}]*$', unicode: true);

  /// Cuts [text] into [Words] and [Pause] parts.
  List<SpeechPart> split(String text) {
    // 1. Cut the text into paragraphs (a blank line between them).
    // 2. Cut each paragraph into sentences.
    // 3. Put a Pause between sentences and between paragraphs.
    final parts = <SpeechPart>[];
    var done = 0; // everything before this place is already in a part
    final paragraphs = text.split(RegExp(r'\n\s*\n'));

    for (final paragraph in paragraphs) {
      // A new line also ends a sentence, so list items stay apart.
      final sentences = [
        for (final line in paragraph.split('\n')) ..._sentencesOf(line),
      ];
      if (sentences.isEmpty) continue;

      if (parts.isNotEmpty) parts.add(const Pause(paragraphPause));
      for (var i = 0; i < sentences.length; i++) {
        if (i > 0) parts.add(const Pause(sentencePause));
        // Remember the text in front (spaces, new lines), so an app can draw
        // the text as it was.
        final start = text.indexOf(sentences[i], done);
        final before = text.substring(done, start);
        parts.add(Words(sentences[i], Script.other, null, before));
        done = start + sentences[i].length;
      }
    }
    return parts;
  }

  // Cuts one line into sentences.
  List<String> _sentencesOf(String line) {
    final sentences = <String>[];
    var start = 0;
    // line.length closes the last sentence, also when it has no end mark.
    for (final end in [..._cutter.ends(line), line.length]) {
      final sentence = line.substring(start, end).trim();
      if (!_onlySigns.hasMatch(sentence)) sentences.add(sentence);
      start = end;
    }
    return sentences;
  }
}
