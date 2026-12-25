import 'sentence_cutter.dart';

final _space = RegExp(r'\s*');

/// The places in [text] where a new sentence starts, without the first one.
///
/// A new line also starts a sentence, so list items stay apart.
List<int> laterSentenceStarts(String text) {
  final ends = {
    ...const SentenceCutter().ends(text),
    for (final line in '\n'.allMatches(text)) line.end,
  };
  final starts = {
    for (final end in ends) _space.matchAsPrefix(text, end)!.end,
  }..remove(text.length);
  return starts.toList()..sort();
}

/// True if [text] ends with the end of a sentence, for example with a dot.
bool endsSentence(String text) =>
    const SentenceCutter().ends(text.trimRight()).contains(
          text.trimRight().length,
        );
