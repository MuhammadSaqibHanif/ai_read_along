import 'package:meta/meta.dart';

/// Removes Markdown symbols from a text that can arrive in pieces.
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
  static final _hidden = RegExp('[\uFDD0-\uFDEF]');

  static final _fenceLine = RegExp(r'^[ \t]*(`{3,}|~{3,})([^`]*)$');
  // An escaped sign "\*", or code between the same number of ` signs.
  static final _escapeOrCode = RegExp(
    r'\\([!-/:-@\[-`{-~])|(?<!`)(`+)(?!`)(.+?)(?<!`)\2(?!`)',
  );

  // At the start of a line.
  static final _quote = RegExp(r'^[ \t]*(>[ \t]?)+');
  static final _ruler =
      RegExp(r'^[ \t]*(([-*_])[ \t]*(\2[ \t]*){2,}|=+[ \t]*)$');
  static final _header = RegExp(r'^[ \t]*#{1,6}[ \t]+');
  static final _headerEnd = RegExp(r'[ \t]+#+[ \t]*$');
  static final _bullet = RegExp(r'^[ \t]*[-*+][ \t]+');
  static final _taskBox = RegExp(r'^([ \t]*(\d+[.)][ \t]+)?)\[[ xX]\][ \t]+');
  static final _linkTarget = RegExp(r'^[ \t]*\[[^\^\]][^\]]*\]:[ \t]*\S+.*$');
  static final _noteStart = RegExp(r'^[ \t]*\[\^[^\]]+\]:[ \t]*');
  static final _tableRow = RegExp(r'^[ \t]*\|.*\|[ \t]*$');
  static final _tableRuler =
      RegExp(r'^[ \t]*\|?[ \t]*:?-+:?[ \t]*(\|[ \t]*:?-+:?[ \t]*)*\|?[ \t]*$');
  static final _cellHasEnd = RegExp(r'[.!?,:;،؟۔。][*_]*$');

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
  static final _webAddress = RegExp(
    r'<?https?://(?:www\.)?([A-Za-z0-9.-]*[A-Za-z0-9])(?::\d+)?'
    r'(?:[/?#](?:[!#-;=?-~]*[#-&*+/-9=@-Z_a-z~-])?)?>?',
  );
  static final _mail = RegExp(r'<([^<>\s@]+@[^<>\s@]+)>');
  static final _lineBreak = RegExp(r'<br[ \t]*/?>', caseSensitive: false);
  static final _stars = RegExp(r'\*+');
  static final _lines = RegExp(r'_+');
  static final _space = RegExp(r'\s');
  static final _wordChar = RegExp(r'[A-Za-z0-9]');
  static final _digit = RegExp(r'\d');

  /// Cleans the next [piece] of the text.
  String add(String piece) {
    final lines = piece.split('\n');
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
    return _cleanInside(result.join('\n'))
        .replaceAll(RegExp(r'[ \t]+'), ' ')
        .replaceAllMapped(
          _hidden,
          (m) => _signs[m[0]!.codeUnitAt(0) - _firstHidden],
        )
        .trim();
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
      return _hide(raw);
    }

    var line = raw.replaceFirst(_quote, '');
    final open = _fenceLine.firstMatch(line);
    if (open != null) {
      _fence = open[1];
      _inTable = false;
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
        return _cleanRow(line);
      }
    }
    _inTable = false;

    if (_ruler.hasMatch(line)) return '';
    if (_linkTarget.hasMatch(line)) return null;
    if (_header.hasMatch(line)) {
      return line.replaceFirst(_header, '').replaceFirst(_headerEnd, '');
    }
    return line
        .replaceFirst(_bullet, '')
        .replaceFirstMapped(_taskBox, (m) => m[1]!)
        .replaceFirst(_noteStart, '');
  }

  // Cleans the rest of a line, when the piece before ended inside it.
  String _cleanRest(String raw) {
    if (_fence != null) return _hide(raw);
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

  String _cleanInside(String text) => text
      .replaceAllMapped(_picture, (m) => m[1]!)
      .replaceAllMapped(_link, (m) => m[1]!)
      .replaceAllMapped(_numberedLink, (m) => m[1]!)
      .replaceAll(_noteNumber, '')
      // Nobody wants to hear a long web address. The name of the site is enough.
      .replaceAllMapped(_webAddress, (m) => m[1]!)
      .replaceAllMapped(_mail, (m) => m[1]!)
      .replaceAll(_lineBreak, '\n')
      .replaceAll('~~', '')
      .replaceAllMapped(_stars, _cleanStars)
      .replaceAllMapped(_lines, _cleanLines)
      .replaceAll('`', '');

  // "**bold**" -> "bold", but "5 * 3", "5*3" and "2 ** 3" keep their sign.
  //
  // We do not look for pairs: in a stream, the second ** of "**One. Two.**"
  // comes later, with another sentence.
  static String _cleanStars(Match m) {
    final sign = m[0]!;
    final (before, after) = _around(m);
    if (sign.length == 1) {
      final free = _space.hasMatch(before) && _space.hasMatch(after);
      final inWord = _wordChar.hasMatch(before) && _wordChar.hasMatch(after);
      return free || inWord ? sign : '';
    }
    final left = m.input.substring(0, m.start).trimRight();
    final right = m.input.substring(m.end).trimLeft();
    final isPower = sign.length == 2 &&
        left.isNotEmpty &&
        right.isNotEmpty &&
        _digit.hasMatch(left[left.length - 1]) &&
        _digit.hasMatch(right[0]);
    return isPower ? sign : '';
  }

  // "_word_" -> "word", but "file_name" stays.
  static String _cleanLines(Match m) {
    final (before, after) = _around(m);
    return _wordChar.hasMatch(before) && _wordChar.hasMatch(after) ? m[0]! : '';
  }

  // The characters before and after the match. The end of a text is a space.
  static (String, String) _around(Match m) => (
        m.start == 0 ? ' ' : m.input[m.start - 1],
        m.end == m.input.length ? ' ' : m.input[m.end],
      );

  static String _hideCode(String line) => line.replaceAllMapped(
        _escapeOrCode,
        (m) => _hide(m[1] ?? m[3]!),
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
