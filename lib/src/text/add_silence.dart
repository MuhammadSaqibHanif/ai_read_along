import 'dart:math';

import '../model/speech_part.dart';

/// Makes the [silent] places of the text silent. A part that is only silent in
/// one place is cut there.
///
/// [silent] are places in the text that the parts were cut from.
List<SpeechPart> addSilence(
  List<SpeechPart> parts,
  List<({int start, int end})> silent,
) {
  if (silent.isEmpty) return parts;
  final places = [...silent]..sort((a, b) => a.start.compareTo(b.start));
  final result = <SpeechPart>[];
  var next = 0;
  var start = 0;
  for (final part in parts) {
    if (part is! Words) {
      result.add(part);
      continue;
    }
    start += part.textBefore.length;
    final end = start + part.text.length;
    // The first place that is not before this part.
    while (next < places.length && places[next].end <= start) {
      next++;
    }
    var before = part.textBefore;
    void add(int from, int to, {required bool isSilent}) {
      final piece = part.text.substring(from - start, to - start);
      final words = piece.trim();
      if (words.isEmpty) {
        before += piece;
        return;
      }
      final at = piece.indexOf(words);
      // A dot that is left alone has nothing to say.
      final create =
          isSilent || _onlySigns.hasMatch(words) ? Words.silent : Words.new;
      result.add(
        create(
          words,
          part.script,
          part.languageTag,
          before + piece.substring(0, at),
        ),
      );
      before = piece.substring(at + words.length);
    }

    var done = start;
    for (var i = next; i < places.length && places[i].start < end; i++) {
      final from = max(places[i].start, done);
      final to = min(places[i].end, end);
      if (to <= from) continue; // inside the place before
      add(done, from, isSilent: false);
      add(from, to, isSilent: true);
      done = to;
    }
    if (done == start) {
      result.add(part); // nothing is silent here
    } else {
      add(done, end, isSilent: false);
    }
    start = end;
  }
  return result;
}

final _onlySigns = RegExp(r'^[\s\p{P}]*$', unicode: true);
