import 'dart:math';

import '../model/speech_part.dart';
import '../model/text_format.dart';

/// Gives every part in [parts] its own piece of [formats].
///
/// [formats] are places in the text that the parts were cut from, sorted by
/// their start.
List<SpeechPart> addFormats(List<SpeechPart> parts, List<FormatRange> formats) {
  if (formats.isEmpty) return parts;
  final result = <SpeechPart>[];
  final active = <FormatRange>[]; // the formats at this place of the text
  var next = 0;
  var start = 0;
  for (final part in parts) {
    if (part is! Words) {
      result.add(part);
      continue;
    }
    start += part.textBefore.length;
    final end = start + part.text.length;
    while (next < formats.length && formats[next].start < end) {
      active.add(formats[next++]);
    }
    active.removeWhere((f) => f.end <= start);
    final own = [
      for (final f in active)
        (
          start: max(f.start, start) - start,
          end: min(f.end, end) - start,
          format: f.format,
        ),
    ]..sort(_byPlace);
    final create = part.isSilent ? Words.silent : Words.new;
    result.add(
      create(part.text, part.script, part.languageTag, part.textBefore, own),
    );
    start = end;
  }
  return result;
}

// A fixed order, so a streamed answer gives the same parts as a full one.
int _byPlace(FormatRange a, FormatRange b) {
  if (a.start != b.start) return a.start.compareTo(b.start);
  if (a.end != b.end) return b.end.compareTo(a.end);
  return a.format.index.compareTo(b.format.index);
}
