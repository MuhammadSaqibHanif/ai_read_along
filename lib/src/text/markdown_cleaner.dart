import 'package:meta/meta.dart';

import '../model/text_format.dart';
import 'web_address.dart';

/// A clean text, and which pieces of it are bold, a heading and so on.
///
/// [before] and [after] are the spaces and new lines around the text.
typedef CleanText = ({
  String before,
  String text,
  String after,
  List<FormatRange> formats,
});

/// Removes Markdown symbols from a text that can arrive in pieces, and
/// remembers what they meant.
///
/// A streamed answer is cleaned sentence by sentence. So this class remembers
/// where the last piece ended: in a code block, in a table, or in a line.
@internal
class MarkdownCleaner {
  String? _fence; // the ``` that opened the code block, or null
  bool _inTable = false;
  bool _atLineStart = true;

  // Signs that Markdown uses. In code, or after a backslash, they are normal
  // text. We hide them as special characters, so no rule can touch them, and
  // put them back at the end. Unicode keeps 0xFDD0 to 0xFDEF free for this.
  static const _signs = r'*_~[]()<>#|!`-+:=\';
  static const _firstHidden = 0xFDD0;

  // The other free characters are marks. They replace the signs that we remove,
  // for example ** becomes _bold. The last step takes them out of the text.
  static const _newBlock = '\uFDE2'; // a new paragraph: nothing is bold now
  static const _starBold = '\uFDE3';
  static const _starItalic = '\uFDE4';
  static const _lineBold = '\uFDE5';
  static const _lineItalic = '\uFDE6';
  static const _strike = '\uFDE7';
  static const _code = '\uFDE8';
  static const _listItem = '\uFDE9';
  static const _firstHeading = 0xFDEA; // to 0xFDEF
  static const _firstMark = 0xFDE2;
  static const _lastMark = 0xFDEF;

  static TextFormat? _formatOf(String mark) => switch (mark) {
        _starBold || _lineBold => TextFormat.bold,
        _starItalic || _lineItalic => TextFormat.italic,
        _strike => TextFormat.strikethrough,
        _code => TextFormat.code,
        _listItem => TextFormat.listItem,
        _ => TextFormat.values.elementAtOrNull(
            mark.codeUnitAt(0) - _firstHeading + TextFormat.heading1.index,
          ),
      };

  // The marks that are open where the last piece ended. A bold text can have
  // more sentences, and in a stream they come one by one.
  final _open = <String>{}; // while we replace signs
  final _drawn = <String>{}; // while we take the marks out
  bool _afterBlock = true; // the line before was not normal text

  static final _fenceLine = RegExp(r'^[ \t]*(`{3,}|~{3,})([^`]*)$');
  // An escaped sign "\*", or code between the same number of ` signs.
  static final _escapeOrCode = RegExp(
    r'\\([!-/:-@\[-`{-~])|(?<!`)(`+)(?!`)(.+?)(?<!`)\2(?!`)',
  );

  // At the start of a line.
  static final _quote = RegExp(r'^[ \t]*(>[ \t]?)+');
  static final _ruler =
      RegExp(r'^[ \t]*(([-*_])[ \t]*(\2[ \t]*){2,}|=+[ \t]*)$');
  static final _header = RegExp(r'^[ \t]*(#{1,6})[ \t]+');
  static final _headerEnd = RegExp(r'[ \t]+#+[ \t]*$');
  static final _bullet = RegExp(r'^[ \t]*[-*+][ \t]+');
  static final _number = RegExp(r'^[ \t]*\d+[.)][ \t]');
  static final _taskBox = RegExp(r'^([ \t]*(\d+[.)][ \t]+)?)\[[ xX]\][ \t]+');
  static final _linkTarget = RegExp(r'^[ \t]*\[[^\^\]][^\]]*\]:[ \t]*\S+.*$');
  static final _noteStart = RegExp(r'^[ \t]*\[\^[^\]]+\]:[ \t]*');
  static final _tableRow = RegExp(r'^[ \t]*\|.*\|[ \t]*$');
  static final _tableRuler =
      RegExp(r'^[ \t]*\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$');
  static final _cellHasEnd = RegExp('[.!?,:;،؟۔。][*_$_code]*\$');

  // Inside a line.
  static const _target = r'\((?:[^()]|\([^()]*\))*\)'; // (url)
  static final _picture = RegExp(r'!\[([^\[\]]*)\]' + _target);
  static final _link = RegExp(r'\[((?:[^\[\]]|\[[^\[\]]*\])+)\]' + _target);
  static final _noteNumber = RegExp(r'\[\^[^\]\s]+\]');
  // "[text][1]". The text needs a letter, so "list[0][1]" stays.
  static final _numberedLink = RegExp(
    r'(?<![A-Za-z0-9_])\[([^\[\]]*\p{L}[^\[\]]*)\]\[[^\[\]]*\]',
    unicode: true,
  );
  static final _mail = RegExp(r'<([^<>\s@]+@[^<>\s@]+)>');
  static final _lineBreak = RegExp(r'<br[ \t]*/?>', caseSensitive: false);
  static final _stars = RegExp('\\*+|$_newBlock');
  static final _lines = RegExp('_+|$_newBlock');
  static final _strikes = RegExp('~~|$_newBlock');
  static final _space = RegExp(r'\s');
  static final _wordChar = RegExp(r'[A-Za-z0-9]');
  static final _digit = RegExp(r'\d');

  /// Cleans the next [piece] of the text.
  CleanText add(String piece) {
    // Files from Windows have "\r\n" at the end of a line.
    final lines = piece.replaceAll('\r\n', '\n').split('\n');
    final result = <String>[];
    for (var i = 0; i < lines.length; i++) {
      final next = i + 1 < lines.length ? lines[i + 1] : '';
      final line = i > 0 || _atLineStart
          ? _cleanLine(lines[i], next)
          : _cleanRest(lines[i]);
      if (line != null) result.add(line);
    }
    _atLineStart =
        (_atLineStart || lines.length > 1) && lines.last.trim().isEmpty;
    return _takeMarksOut(_cleanInside(result.join('\n')));
  }

  // The last step: takes the marks out and remembers their places. It also
  // brings the hidden signs back, and makes one space of many.
  CleanText _takeMarksOut(String marked) {
    final out = StringBuffer();
    final formats = <FormatRange>[];
    final starts = {for (final mark in _drawn) mark: 0};

    void close(String mark) {
      final start = starts.remove(mark)!;
      final format = _formatOf(mark);
      if (format == null || start == out.length) return;
      formats.add((start: start, end: out.length, format: format));
    }

    var afterSpace = false;
    for (final unit in marked.codeUnits) {
      if (unit >= _firstMark && unit <= _lastMark) {
        final mark = String.fromCharCode(unit);
        if (mark == _newBlock) {
          starts.keys.toList().forEach(close);
        } else if (starts.containsKey(mark)) {
          close(mark);
        } else {
          starts[mark] = out.length;
        }
        continue;
      }
      final isSpace = unit == 0x20 || unit == 0x09;
      if (isSpace && afterSpace) continue;
      afterSpace = isSpace;
      if (unit == 0x0A) {
        // Headings and list items are only one line long.
        starts.keys
            .where((m) => m.codeUnitAt(0) >= _listItem.codeUnitAt(0))
            .toList()
            .forEach(close);
      }
      if (isSpace) {
        out.write(' ');
      } else if (unit >= _firstHidden && unit < _firstMark) {
        out.write(_signs[unit - _firstHidden]);
      } else {
        out.writeCharCode(unit);
      }
    }
    _drawn
      ..clear()
      ..addAll(starts.keys);
    starts.keys.toList().forEach(close);

    // Without the spaces around the text, all places move to the left.
    final full = out.toString();
    final text = full.trim();
    final left = full.length - full.trimLeft().length;
    final moved = [
      for (final (:start, :end, :format) in formats)
        (
          start: (start - left).clamp(0, text.length),
          end: (end - left).clamp(0, text.length),
          format: format,
        ),
    ]..removeWhere((f) => f.start == f.end);
    moved.sort((a, b) => a.start.compareTo(b.start));
    return (
      before: full.substring(0, left),
      text: text,
      after: full.substring(left + text.length),
      formats: moved,
    );
  }

  // Marks the start of a new paragraph, heading or list item.
  String _block(String line, [String mark = '']) {
    _afterBlock = mark.isNotEmpty || line.trim().isEmpty;
    return '$_newBlock$mark$line';
  }

  // Cleans a full line. Null means: this line is only a sign, drop it.
  String? _cleanLine(String raw, String next) {
    final fence = _fence;
    if (fence != null) {
      final end = raw.trim();
      // The same sign, at least as long, closes the block.
      if (end.startsWith(fence) && end.replaceAll(fence[0], '').isEmpty) {
        _fence = null;
        return null;
      }
      return _block('$_code${_hide(raw)}$_code');
    }

    var line = raw.replaceFirst(_quote, '');
    final open = _fenceLine.firstMatch(line);
    if (open != null) {
      _fence = open[1];
      _inTable = false;
      _afterBlock = true;
      return null;
    }

    line = _hideCode(line);
    if (line.contains('|')) {
      if (_tableRuler.hasMatch(line)) {
        _inTable = true;
        return null;
      }
      final isHeader = next.contains('|') && _tableRuler.hasMatch(next);
      if (_inTable || isHeader || _tableRow.hasMatch(line)) {
        _inTable = true;
        return _block(_cleanRow(line));
      }
    }
    if (_inTable) _afterBlock = true;
    _inTable = false;

    if (_ruler.hasMatch(line)) return _block('');
    if (_linkTarget.hasMatch(line)) return null;
    final header = _header.firstMatch(line);
    if (header != null) {
      return _block(
        line.substring(header.end).replaceFirst(_headerEnd, ''),
        String.fromCharCode(_firstHeading + header[1]!.length - 1),
      );
    }
    final isListItem = _bullet.hasMatch(line);
    final text = line
        .replaceFirst(_bullet, '')
        .replaceFirstMapped(_taskBox, (m) => m[1]!)
        .replaceFirst(_noteStart, '');
    if (isListItem) return _block(text, _listItem);
    if (_afterBlock || text.trim().isEmpty || _number.hasMatch(text)) {
      return _block(text);
    }
    return text;
  }

  // Cleans the rest of a line, when the piece before ended inside it.
  String _cleanRest(String raw) {
    if (_fence != null) return '$_code${_hide(raw)}$_code';
    final line = _hideCode(raw);
    return _inTable && line.contains('|') ? _cleanRow(line) : line;
  }

  // "| Ali | 5 |" -> "Ali, 5", so the voice makes a short stop between cells.
  String _cleanRow(String line) {
    final row = StringBuffer();
    for (final cell in line.split('|').map((c) => c.trim())) {
      if (cell.isEmpty) continue;
      if (row.isNotEmpty) {
        row.write(_cellHasEnd.hasMatch(row.toString()) ? ' ' : ', ');
      }
      row.write(cell);
    }
    return row.toString();
  }

  String _cleanInside(String text) => shortenWebAddresses(
        text
            .replaceAllMapped(_picture, (m) => m[1]!)
            .replaceAllMapped(_link, (m) => m[1]!)
            .replaceAllMapped(_numberedLink, (m) => m[1]!)
            .replaceAll(_noteNumber, ''),
      )
          .replaceAllMapped(_mail, (m) => m[1]!)
          .replaceAll(_lineBreak, '\n')
          .replaceAllMapped(_strikes, _cleanStrikes)
          .replaceAllMapped(_stars, _cleanStars)
          .replaceAllMapped(_lines, _cleanLines)
          .replaceAll('`', '');

  // "**bold**" -> "bold", but "5 * 3", "5*3" and "2 ** 3" keep their sign.
  //
  // We do not look for pairs: in a stream, the second ** of "**One. Two.**"
  // comes later, with another sentence. Without a second **, the text is bold
  // until the paragraph ends.
  String _cleanStars(Match m) {
    final sign = m[0]!;
    if (sign == _newBlock) {
      return _closeAll(sign, const [_starBold, _starItalic]);
    }
    final (before, after) = _around(m);
    if (sign.length == 1) {
      final free = _space.hasMatch(before) && _space.hasMatch(after);
      final inWord = _wordChar.hasMatch(before) && _wordChar.hasMatch(after);
      return free || inWord ? sign : _toggle(m, const [_starItalic]);
    }
    // "2 ** 3" is math, but in "2024 **5 apps**" the sign opens a bold text.
    if (sign.length == 2 && _space.hasMatch(before) == _space.hasMatch(after)) {
      final (left, right) = _around(m, skipSpaces: true);
      if (_digit.hasMatch(left) && _digit.hasMatch(right)) return sign;
    }
    return _toggle(m, [
      if (sign.length < 4) _starBold,
      if (sign.length == 3) _starItalic,
    ]);
  }

  // "_word_" -> "word", but "file_name" stays.
  String _cleanLines(Match m) {
    final sign = m[0]!;
    if (sign == _newBlock) {
      return _closeAll(sign, const [_lineBold, _lineItalic]);
    }
    final (before, after) = _around(m);
    if (_wordChar.hasMatch(before) && _wordChar.hasMatch(after)) return sign;
    return _toggle(m, [
      if (sign.length == 2 || sign.length == 3) _lineBold,
      if (sign.length.isOdd && sign.length < 4) _lineItalic,
    ]);
  }

  String _cleanStrikes(Match m) => m[0] == _newBlock
      ? _closeAll(_newBlock, const [_strike])
      : _toggle(m, const [_strike]);

  String _closeAll(String sign, List<String> marks) {
    _open.removeAll(marks);
    return sign;
  }

  // Opens or closes the [marks]. "** " cannot open, and " **a" cannot close.
  String _toggle(Match m, List<String> marks) {
    final (before, after) = _around(m);
    final canOpen = !_space.hasMatch(after);
    final canClose = !_space.hasMatch(before) || !canOpen;
    final result = StringBuffer();
    for (final mark in marks) {
      final isOpen = _open.contains(mark);
      if (isOpen ? !canClose : !canOpen) continue;
      isOpen ? _open.remove(mark) : _open.add(mark);
      result.write(mark);
    }
    return result.toString();
  }

  // The characters before and after the match. Marks do not count, and the end
  // of a text is a space.
  static (String, String) _around(Match m, {bool skipSpaces = false}) {
    final text = m.input;
    bool skip(int i) {
      final unit = text.codeUnitAt(i);
      return unit >= _firstMark && unit <= _lastMark ||
          skipSpaces && _space.hasMatch(text[i]);
    }

    var left = m.start - 1;
    while (left >= 0 && skip(left)) {
      left--;
    }
    var right = m.end;
    while (right < text.length && skip(right)) {
      right++;
    }
    return (
      left < 0 ? ' ' : text[left],
      right == text.length ? ' ' : text[right],
    );
  }

  static String _hideCode(String line) => line.replaceAllMapped(
        _escapeOrCode,
        (m) => m[1] != null ? _hide(m[1]!) : '$_code${_hide(m[3]!)}$_code',
      );

  static String _hide(String text) {
    final hidden = StringBuffer();
    for (final unit in text.codeUnits) {
      final i = unit < 0x80 ? _signs.indexOf(String.fromCharCode(unit)) : -1;
      hidden.writeCharCode(i < 0 ? unit : _firstHidden + i);
    }
    return hidden.toString();
  }
}
