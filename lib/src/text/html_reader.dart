import 'package:html/dom.dart';
import 'package:html/parser.dart';
import 'package:meta/meta.dart';

import '../model/text_format.dart';
import 'web_address.dart';

/// The text of a page, its [formats], and the places that the voice must not
/// read ([silent]).
typedef HtmlText = ({
  String text,
  List<FormatRange> formats,
  List<({int start, int end})> silent,
});

/// Takes the text out of an HTML page, like a browser shows it.
@internal
class HtmlReader {
  /// [hide] and [silent] are CSS selectors.
  HtmlReader({this.hide, this.silent});

  /// Elements that are not in the text.
  final String? hide;

  /// Elements that are in the text, but the voice does not read them.
  final String? silent;

  // Nothing in these elements is text of the page.
  static const _notText = {
    'audio', 'button', 'canvas', 'head', 'iframe', 'input', 'math', //
    'noscript', 'object', 'rp', 'rt', 'script', 'select', 'style', 'svg',
    'template', 'textarea', 'video',
  };

  // An empty line comes before and after these.
  static const _paragraphs = {
    'blockquote', 'dl', 'figure', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', //
    'hr', 'ol', 'p', 'pre', 'table', 'ul',
  };

  // A new line comes before and after these.
  static const _lines = {
    'address', 'article', 'aside', 'caption', 'dd', 'details', 'div', //
    'dt', 'fieldset', 'figcaption', 'footer', 'form', 'header', 'legend',
    'li', 'main', 'nav', 'section', 'summary', 'tr',
  };

  static const _formats = {
    'b': TextFormat.bold,
    'strong': TextFormat.bold,
    'i': TextFormat.italic,
    'em': TextFormat.italic,
    'cite': TextFormat.italic,
    's': TextFormat.strikethrough,
    'strike': TextFormat.strikethrough,
    'del': TextFormat.strikethrough,
    'code': TextFormat.code,
    'kbd': TextFormat.code,
    'samp': TextFormat.code,
    'tt': TextFormat.code,
    'pre': TextFormat.code,
    'h1': TextFormat.heading1,
    'h2': TextFormat.heading2,
    'h3': TextFormat.heading3,
    'h4': TextFormat.heading4,
    'h5': TextFormat.heading5,
    'h6': TextFormat.heading6,
  };

  static final _spaces = RegExp('[ \\t\\r\\n\\f\u00A0]+');
  static final _displayNone = RegExp(r'display\s*:\s*none');
  static final _endMark = RegExp(r'[.!?,:;،؟۔。]$');

  final _out = StringBuffer();
  final _ranges = <FormatRange>[];
  final _silentRanges = <({int start, int end})>[];
  var _hidden = const <Element>{};
  var _silent = const <Element>{};

  // We write these only when the next text comes, so there are no spaces or
  // empty lines at the end.
  int _newLines = 0; // 2 = a new paragraph
  String _space = ''; // a space, or ", " between two cells of a table

  // The elements that are open now, but have no text yet.
  final _waiting = <_Open>[];
  final _openFormats = <TextFormat>{}; // <pre><code> is code only once
  _Open? _item; // the list item of this line
  bool _afterNumber = false; // the text comes after "1.", on the same line
  bool _inPre = false; // here, a new line in the page is a new line
  String _last = ''; // the last words

  /// Reads the page. Use a new reader for each page.
  HtmlText read(String html) {
    final page = parse(html);
    _hidden = _find(page, hide);
    _silent = _find(page, silent);
    final body = page.body;
    if (body != null) _children(body);
    _ranges.sort((a, b) => a.start.compareTo(b.start));
    return (text: '$_out', formats: _ranges, silent: _silentRanges);
  }

  static Set<Element> _find(Document page, String? selector) =>
      selector == null ? const {} : page.querySelectorAll(selector).toSet();

  void _children(Element parent) {
    for (final node in parent.nodes) {
      switch (node) {
        case Text():
          _text(node.data);
        case Element():
          _element(node);
      }
    }
  }

  void _element(Element e) {
    if (_isHidden(e)) return;
    switch (e.localName) {
      case 'br':
        _newLine(_newLines + 1);
        return;
      case 'img':
        _text(e.attributes['alt'] ?? '');
        return;
      case 'td' || 'th':
        _cell(e);
        return;
    }

    final lines = _linesAround(e);
    _newLine(lines);
    final format = _formats[e.localName];
    final isNewFormat = format != null && _openFormats.add(format);
    final number = e.localName == 'li' ? _numberOf(e) : null;
    final open = [
      if (_isSilent(e)) _Open(null),
      if (isNewFormat) _Open(format),
      if (e.localName == 'li' && number == null) _Open(TextFormat.listItem),
    ];
    _waiting.addAll(open);
    if (number != null) {
      _write('$number.');
      _space = ' ';
      _afterNumber = true;
    }
    final wasInPre = _inPre;
    _inPre = _inPre || e.localName == 'pre';
    _children(e);
    _inPre = wasInPre;
    open.forEach(_close);
    if (isNewFormat) _openFormats.remove(format);
    _afterNumber = false; // the item can be empty
    _newLine(lines);
  }

  bool _isSilent(Element e) =>
      _silent.contains(e) || e.attributes['aria-hidden'] == 'true';

  bool _isHidden(Element e) =>
      _notText.contains(e.localName) ||
      _hidden.contains(e) ||
      e.attributes.containsKey('hidden') ||
      _displayNone.hasMatch(e.attributes['style'] ?? '') ||
      // The small number of a footnote: "word<sup><a href="#n1">1</a></sup>".
      e.localName == 'sup' && e.querySelector('a') != null;

  static int _linesAround(Element e) {
    final name = e.localName;
    // A list in a list has no empty line around it.
    final isInnerList = (name == 'ul' || name == 'ol') &&
        const {'li', 'ul', 'ol'}.contains(e.parent?.localName);
    if (isInnerList) return 1;
    // In a small table cell, <p> makes no new paragraph.
    if (_paragraphs.contains(name)) return _isInSmallCell(e) ? 0 : 2;
    return _lines.contains(name) && !_isInSmallCell(e) ? 1 : 0;
  }

  // The number of an item of an <ol>, or null.
  static int? _numberOf(Element item) {
    final list = item.parent;
    if (list == null || list.localName != 'ol') return null;
    var number = int.tryParse(list.attributes['start'] ?? '') ?? 1;
    for (final other in list.children.where((c) => c.localName == 'li')) {
      number = int.tryParse(other.attributes['value'] ?? '') ?? number;
      if (other == item) return number;
      number++;
    }
    return null;
  }

  // "Ali, 5": the voice makes a short stop between two cells.
  void _cell(Element cell) {
    if (!_isSmall(cell)) _newLine(1);
    final open = _isSilent(cell) ? _Open(null) : null;
    if (open != null) _waiting.add(open);
    final before = _out.length;
    _children(cell);
    if (open != null) _close(open);
    if (!_isSmall(cell)) {
      _newLine(1);
    } else if (_out.length > before) {
      _space = _endMark.hasMatch(_last) ? ' ' : ', ';
    }
  }

  // Some pages use a table for their design. Then a cell holds many blocks.
  static bool _isSmall(Element cell) => cell.children.length < 2
      ? cell.children.every((c) => c.children.every((c) => !_isBlock(c)))
      : cell.children.every((c) => !_isBlock(c));

  static bool _isBlock(Element e) =>
      _paragraphs.contains(e.localName) || _lines.contains(e.localName);

  static bool _isInSmallCell(Element e) {
    final parent = e.parent;
    return parent != null &&
        (parent.localName == 'td' || parent.localName == 'th') &&
        _isSmall(parent);
  }

  void _newLine(int count) {
    if (count == 0 || _afterNumber) return;
    if (count > _newLines) _newLines = count > 2 ? 2 : count;
    _space = '';
  }

  void _text(String data) {
    // The browser may break a word at a soft hyphen. The voice must not.
    final text = shortenWebAddresses(data.replaceAll('\u00AD', ''));
    if (!_inPre) {
      _words(text);
      return;
    }
    for (final (i, line) in text.split('\n').indexed) {
      if (i > 0) _newLine(_newLines + 1);
      _words(line);
    }
  }

  void _words(String text) {
    final words = text.replaceAll(_spaces, ' ');
    if (words.startsWith(' ') && _space.isEmpty) _space = ' ';
    if (words.trim().isEmpty) return;
    _write(words.trim());
    if (words.endsWith(' ')) _space = ' ';
  }

  void _write(String words) {
    if (_newLines > 0) {
      _item?.end = _out.length; // the dot is only for the first line
      _item = null;
    }
    if (_out.isNotEmpty) _out.write(_newLines > 0 ? '\n' * _newLines : _space);
    _newLines = 0;
    _space = '';
    _afterNumber = false;
    for (final open in _waiting) {
      open.start = _out.length;
      if (open.format == TextFormat.listItem) _item = open;
    }
    _waiting.clear();
    _out.write(words);
    _last = words;
  }

  void _close(_Open open) {
    final start = open.start;
    if (start == null) {
      _waiting.remove(open); // it had no text
      return;
    }
    final end = open.end ?? _out.length;
    final format = open.format;
    if (format == null) {
      _silentRanges.add((start: start, end: end));
    } else {
      _ranges.add((start: start, end: end, format: format));
    }
  }
}

class _Open {
  _Open(this.format);

  final TextFormat? format; // null = the voice does not read it
  int? start;
  int? end; // null = where the element ends
}
