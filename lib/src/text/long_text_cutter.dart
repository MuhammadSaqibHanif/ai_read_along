/// Cuts [text] into pieces of at most [max] letters.
///
/// Android refuses a text that is too long (usually over 4000 letters).
/// We cut at a space if we can, then at a comma, and only then in a word.
/// All pieces together are exactly [text], so word positions stay correct.
List<({int start, int end})> cutLongText(String text, int max) {
  assert(max > 1, 'An emoji needs 2 places');
  final pieces = <({int start, int end})>[];
  var start = 0;
  while (text.length - start > max) {
    final last = start + max - 1; // the last letter that still fits
    var end = text.lastIndexOf(_space, last) + 1;
    if (end <= start) end = text.lastIndexOf(_comma, last) + 1;
    if (end <= start) {
      end = start + max;
      // An emoji uses 2 places. Never cut it in the middle.
      if ((text.codeUnitAt(end) & 0xFC00) == 0xDC00) end--;
    }
    pieces.add((start: start, end: end));
    start = end;
  }
  if (start < text.length) pieces.add((start: start, end: text.length));
  return pieces;
}

final _space = RegExp(r'\s');
// Chinese and Japanese have no spaces, so their marks are here too.
final _comma = RegExp('[,،;؛:，、。！？]');
