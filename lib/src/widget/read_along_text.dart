import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

import '../../ai_read_along.dart';
import 'speech_errors.dart';

/// Tells you if the user can see the spoken word, and scrolls back to it.
///
/// Give it to a [ReadAlongText]. `ReadAlongPlayBar` can show a button for it.
/// Call [dispose] when your screen closes.
class ReadAlongTextController {
  final _isWordVisible = ValueNotifier(true);
  _ReadAlongTextState? _text;

  /// False when the user has scrolled away from the spoken word. Then you can
  /// show a "back" button. It is true when nothing is read.
  ValueListenable<bool> get isWordVisible => _isWordVisible;

  /// Scrolls to the spoken word. After this, the text follows the voice again.
  void showWord() => _text?._showWord();

  /// Frees the controller. After this, you cannot use it again.
  void dispose() => _isWordVisible.dispose();
}

/// Shows a text and highlights the word that [readAlong] is speaking.
///
/// ```dart
/// SingleChildScrollView(
///   child: ReadAlongText(readAlong: readAlong, markdown: answer),
/// )
///
/// // Start reading, for example from a button:
/// readAlong.speakMarkdown(answer);
/// ```
///
/// * It scrolls to the spoken word. When the user scrolls away, it waits until
///   the spoken word is on the screen again.
/// * When the user taps a word, reading starts from that word.
/// * Arabic and Urdu paragraphs are shown from right to left.
/// * Bold text, headings, lists and code look like that. See [formatStyles].
///
/// Without [markdown] and [parts] it shows what [readAlong] is reading. Use
/// this with [AiReadAlong.speakStream].
///
/// The widget does not scroll by itself. Put it in a scroll view.
class ReadAlongText extends StatefulWidget {
  /// Creates the widget. Give it [markdown] or [parts], not both.
  const ReadAlongText({
    super.key,
    required this.readAlong,
    this.markdown,
    this.parts,
    this.voiceMap = const VoiceMap(),
    this.controller,
    this.style,
    this.wordStyle,
    this.sentenceStyle,
    this.showFormats = true,
    this.formatStyles = const {},
    this.paragraphSpacing = 12,
    this.autoScroll = true,
    this.tapToRead = true,
    this.onError,
  }) : assert(
          markdown == null || parts == null,
          'Use markdown or parts, not both',
        );

  /// The reader that speaks the text.
  final AiReadAlong readAlong;

  /// The text to show. Markdown symbols are not shown: `**bold**` is bold.
  /// Plain text works too.
  /// Read it with [AiReadAlong.speakMarkdown].
  final String? markdown;

  /// The parts to show, if you made them yourself.
  /// Read them with [AiReadAlong.speakParts].
  final List<SpeechPart>? parts;

  /// The voices to use when a tap starts the reading.
  final VoiceMap voiceMap;

  /// Tells you if the user has scrolled away from the spoken word.
  final ReadAlongTextController? controller;

  /// The style of the text. The default is the text style around the widget.
  final TextStyle? style;

  /// The style of the spoken word. The default is a yellow background.
  ///
  /// Change only colors here. A bold word is wider, so the text would jump.
  final TextStyle? wordStyle;

  /// The style of the sentence that is read now. The default is a light yellow
  /// background. Use `TextStyle()` to turn it off.
  ///
  /// Some phones do not report single words. They show only this style.
  final TextStyle? sentenceStyle;

  /// Shows bold text, headings, lists and code. With false, all text looks the
  /// same.
  final bool showFormats;

  /// Changes how a format looks, for example the color of headings.
  ///
  /// ```dart
  /// formatStyles: const {
  ///   TextFormat.heading1: TextStyle(color: Color(0xFF00695C)),
  /// }
  /// ```
  ///
  /// Your style is added to the default one. For [TextFormat.listItem] it is
  /// the style of the whole line.
  final Map<TextFormat, TextStyle> formatStyles;

  /// The space between two paragraphs.
  final double paragraphSpacing;

  /// Scrolls to the spoken word if it is not on the screen.
  final bool autoScroll;

  /// Starts to read from the word that the user taps.
  final bool tapToRead;

  /// Called if the phone cannot speak after a tap on a word.
  final void Function(SpeechException error)? onError;

  @override
  State<ReadAlongText> createState() => _ReadAlongTextState();
}

// What we highlight now. word is null if the phone did not send a word yet.
typedef _Position = ({int part, WordRange? word});

class _ReadAlongTextState extends State<ReadAlongText> {
  final _subs = <StreamSubscription<Object?>>[];
  final _position = ValueNotifier<_Position?>(null);
  List<SpeechPart> _parts = const [];
  List<_Line> _lines = const [];

  // True if readAlong reads the text that we show (and not another text).
  bool _isOurText = false;

  // False after the user has scrolled away from the spoken word.
  bool _following = true;
  ScrollPosition? _scroll;

  // Where the spoken word was the last time.
  (RenderBox line, Rect word)? _shown;

  bool get _showsReader => widget.markdown == null && widget.parts == null;

  @override
  void initState() {
    super.initState();
    widget.controller?._text = this;
    _listen();
    _loadParts();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final scroll = Scrollable.maybeOf(context)?.position;
    if (scroll == _scroll) return;
    _scroll?.removeListener(_onScroll);
    _scroll = scroll?..addListener(_onScroll);
  }

  @override
  void didUpdateWidget(ReadAlongText old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      if (old.controller?._text == this) old.controller?._text = null;
      widget.controller?._text = this;
      _tellController();
    }
    if (old.readAlong != widget.readAlong) {
      _cancel();
      _listen();
    }
    if (old.readAlong != widget.readAlong ||
        old.markdown != widget.markdown ||
        !listEquals(old.parts, widget.parts)) {
      _loadParts();
    }
  }

  @override
  void dispose() {
    _cancel();
    if (widget.controller?._text == this) widget.controller?._text = null;
    _scroll?.removeListener(_onScroll);
    _position.dispose();
    super.dispose();
  }

  void _listen() {
    final readAlong = widget.readAlong;
    _subs.addAll([
      readAlong.partsChanged.listen((_) => _onPartsChanged()),
      readAlong.partStarts.listen((_) => _updatePosition()),
      readAlong.partRanges.listen((_) => _updatePosition()),
      readAlong.done.listen((_) => _updatePosition()),
    ]);
  }

  void _cancel() {
    for (final sub in _subs) {
      unawaited(sub.cancel());
    }
    _subs.clear();
  }

  void _onPartsChanged() {
    if (_showsReader) {
      setState(_loadParts);
    } else {
      _isOurText = listEquals(_parts, widget.readAlong.parts);
      _updatePosition();
    }
  }

  void _loadParts() {
    final markdown = widget.markdown;
    _parts = markdown != null
        ? AiReadAlong.partsOf(markdown)
        : widget.parts ?? widget.readAlong.parts;
    _lines = _Line.fromParts(_parts);
    _isOurText = _showsReader || listEquals(_parts, widget.readAlong.parts);
    _updatePosition();
  }

  void _updatePosition() {
    final part = widget.readAlong.currentPart;
    if (!_isOurText || part == null) {
      _position.value = null;
      _following = true; // the next reading scrolls again
      _shown = null;
      _tellController();
      return;
    }
    final word = widget.readAlong.currentWord;
    _position.value = (
      part: part,
      word: word == null ? null : (start: word.start, end: word.end),
    );
  }

  void _onScroll() {
    // Only a finger changes this direction. Our own animation does not.
    if (_scroll?.userScrollDirection != ScrollDirection.idle) {
      // Without a spoken word there is nothing to scroll away from.
      _following = _position.value == null;
    }
    _tellController();
  }

  // Tells the controller if the user can see the spoken word.
  void _tellController() {
    final controller = widget.controller;
    if (controller == null) return;
    final (line, word) = _shown ?? (null, null);
    final isVisible = _position.value == null ||
        line == null ||
        word == null ||
        !line.attached ||
        // We scroll to the word by ourselves in a moment.
        (_following && widget.autoScroll) ||
        _isVisible(line, word);
    if (isVisible == controller._isWordVisible.value) return;
    // Other widgets listen to it, and they cannot change while Flutter builds.
    if (SchedulerBinding.instance.schedulerPhase ==
        SchedulerPhase.persistentCallbacks) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _tellController();
      });
    } else {
      controller._isWordVisible.value = isVisible;
    }
  }

  // The scroll offset that puts [rect] of [line] at the top (0) or bottom (1).
  double? _offsetFor(RenderBox line, Rect rect, double alignment) =>
      RenderAbstractViewport.maybeOf(line)
          ?.getOffsetToReveal(line, alignment, rect: rect)
          .offset;

  bool _isVisible(RenderBox line, Rect rect) {
    final a = _offsetFor(line, rect, 0);
    final b = _offsetFor(line, rect, 1);
    final now = _scroll?.pixels;
    if (a == null || b == null || now == null) return true; // cannot scroll
    return a < b ? (now >= a && now <= b) : (now >= b && now <= a);
  }

  // A line tells us where the spoken word is, so we can scroll to it.
  void _show(RenderBox line, Rect word) {
    _shown = (line, word);
    if (widget.autoScroll) _follow(line, word);
    _tellController();
  }

  void _follow(RenderBox line, Rect word) {
    if (!_following) {
      // The user scrolled away. Follow again when the word is back in view.
      final isDragging = _scroll?.isScrollingNotifier.value ?? false;
      if (isDragging || !_isVisible(line, word)) return;
      _following = true;
    }
    // Keep one free line below and above the word.
    final withSpace = Rect.fromLTRB(
      word.left,
      word.top - word.height,
      word.right,
      word.bottom + word.height,
    );
    if (!_isVisible(line, withSpace)) _scrollTo(line, word);
  }

  void _scrollTo(RenderBox line, Rect word) {
    final scroll = _scroll;
    final offset = _offsetFor(line, word, 0.25);
    if (scroll == null || offset == null) return;
    final target = offset.clamp(scroll.minScrollExtent, scroll.maxScrollExtent);
    if (target == scroll.pixels) return;
    if (MediaQuery.disableAnimationsOf(context)) {
      scroll.jumpTo(target);
    } else {
      unawaited(
        scroll.animateTo(
          target,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        ),
      );
    }
  }

  // The user wants to go back to the spoken word.
  void _showWord() {
    final (line, word) = _shown ?? (null, null);
    if (_position.value == null || line == null || word == null) return;
    if (!line.attached) return;
    _following = true;
    _scrollTo(line, word);
    _tellController();
  }

  Future<void> _readFrom(int part, int offset) {
    _following = true;
    final reading = _isOurText
        ? widget.readAlong.speakFrom(part, offset: offset)
        : widget.readAlong.speakParts(
            _parts,
            voiceMap: widget.voiceMap,
            startPart: part,
            startOffset: offset,
          );
    return handleSpeechErrors(
      reading,
      onError: widget.onError,
      action: 'while reading from the tapped word',
    );
  }

  // The look of each format. Headings get bigger with the text.
  Map<TextFormat, TextStyle> _formatStyles(TextStyle base) {
    final size = base.fontSize ?? 14;
    TextStyle heading(double scale) =>
        TextStyle(fontSize: size * scale, fontWeight: FontWeight.bold);
    final styles = {
      TextFormat.bold: const TextStyle(fontWeight: FontWeight.bold),
      TextFormat.italic: const TextStyle(fontStyle: FontStyle.italic),
      TextFormat.strikethrough:
          const TextStyle(decoration: TextDecoration.lineThrough),
      TextFormat.code: const TextStyle(
        fontFamily: 'monospace', // Android has it, an iPhone has Menlo
        fontFamilyFallback: ['Menlo', 'Courier'],
      ),
      TextFormat.heading1: heading(1.5),
      TextFormat.heading2: heading(1.3),
      TextFormat.heading3: heading(1.15),
      TextFormat.heading4: heading(1),
      TextFormat.heading5: heading(1),
      TextFormat.heading6: heading(1),
    };
    widget.formatStyles.forEach(
      (format, style) =>
          styles[format] = (styles[format] ?? const TextStyle()).merge(style),
    );
    return styles;
  }

  @override
  Widget build(BuildContext context) {
    final base = DefaultTextStyle.of(context).style.merge(widget.style);
    final formats = widget.showFormats
        ? _formatStyles(base)
        : const <TextFormat, TextStyle>{};
    // Light text means a dark page. This works with every design, not only
    // Material.
    final color = base.color;
    final isDark = color == null
        ? MediaQuery.platformBrightnessOf(context) == Brightness.dark
        : color.computeLuminance() > 0.5;
    final word = widget.wordStyle ??
        TextStyle(
          backgroundColor:
              isDark ? const Color(0x80FFC107) : const Color(0xB3FFD54F),
        );
    final sentence = widget.sentenceStyle ??
        TextStyle(
          backgroundColor:
              isDark ? const Color(0x26FFC107) : const Color(0x40FFD54F),
        );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, line) in _lines.indexed)
          Padding(
            padding: EdgeInsets.only(
              top: i > 0 && line.isNewParagraph ? widget.paragraphSpacing : 0,
            ),
            child: _withBlock(
              line,
              base.merge(formats[line.block]),
              (style) => _LineView(
                line: line,
                position: _position,
                style: style,
                formatStyles: formats,
                wordStyle: word,
                sentenceStyle: sentence,
                onWordShown: _show,
                onWordTap: widget.tapToRead ? _readFrom : null,
              ),
            ),
          ),
      ],
    );
  }

  // Puts a dot in front of a list item, and tells a screen reader about a
  // heading.
  Widget _withBlock(
    _Line line,
    TextStyle style,
    Widget Function(TextStyle style) build,
  ) {
    final block = widget.showFormats ? line.block : null;
    if (block == null) return build(style);
    if (block.isHeading) return Semantics(header: true, child: build(style));
    return Directionality(
      textDirection: line.direction ?? Directionality.of(context),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsetsDirectional.only(start: 4, end: 8),
            child: ExcludeSemantics(
              child: RichText(
                text: TextSpan(text: '•', style: style),
                textDirection: TextDirection.ltr,
                textScaler: MediaQuery.textScalerOf(context),
              ),
            ),
          ),
          Expanded(child: build(style)),
        ],
      ),
    );
  }
}

// Where one part is inside the text of a line.
typedef _Piece = ({int part, int sentence, int start, int end});

// One line of the original text (a paragraph or a list item).
class _Line {
  _Line(this.isNewParagraph);

  final bool isNewParagraph;
  final pieces = <_Piece>[];
  final formats = <FormatRange>[]; // places in the text of this line
  TextFormat? block; // a heading or a list item, or null
  String text = '';
  TextDirection? direction; // null = the direction of the app

  static List<_Line> fromParts(List<SpeechPart> parts) {
    final lines = <_Line>[];
    var sentence = 0;
    for (final (i, part) in parts.indexed) {
      switch (part) {
        case Pause():
          sentence++;
        case Words(
            :final text,
            :final script,
            :final textBefore,
            :final formats
          ):
          final newLines = '\n'.allMatches(textBefore).length;
          if (lines.isEmpty || newLines > 0) {
            lines.add(_Line(newLines > 1));
          } else {
            lines.last.text += textBefore;
          }
          final line = lines.last;
          final start = line.text.length;
          line.text += text;
          line.pieces.add(
            (part: i, sentence: sentence, start: start, end: line.text.length),
          );
          for (final (start: from, :end, :format) in formats) {
            if (format.isHeading || format == TextFormat.listItem) {
              // Only the start of a line can say what the line is.
              if (start == 0 && from == 0) line.block = format;
            } else {
              line.formats
                  .add((start: start + from, end: start + end, format: format));
            }
          }
          // The first real letter decides the direction.
          line.direction ??= switch (script) {
            Script.arabic || Script.hebrew => TextDirection.rtl,
            Script.other => null,
            _ => TextDirection.ltr,
          };
      }
    }
    return lines;
  }
}

// Draws one line. Only the line with the spoken word is built again.
class _LineView extends StatefulWidget {
  const _LineView({
    required this.line,
    required this.position,
    required this.style,
    required this.formatStyles,
    required this.wordStyle,
    required this.sentenceStyle,
    required this.onWordShown,
    required this.onWordTap,
  });

  final _Line line;
  final ValueListenable<_Position?> position;
  final TextStyle style;
  final Map<TextFormat, TextStyle> formatStyles; // empty = show no formats
  final TextStyle wordStyle;
  final TextStyle sentenceStyle;
  final void Function(RenderBox line, Rect word) onWordShown;
  final void Function(int part, int offset)? onWordTap;

  @override
  State<_LineView> createState() => _LineViewState();
}

class _LineViewState extends State<_LineView> {
  final _textKey = GlobalKey();

  // Places in the text of this line. null = nothing to highlight here.
  ({TextRange sentence, TextRange? word})? _marks;

  RenderParagraph? get _paragraph =>
      _textKey.currentContext?.findRenderObject() as RenderParagraph?;

  @override
  void initState() {
    super.initState();
    widget.position.addListener(_onPosition);
    _marks = _findMarks();
    if (_marks != null) _showWord();
  }

  @override
  void didUpdateWidget(_LineView old) {
    super.didUpdateWidget(old);
    if (old.position != widget.position) {
      old.position.removeListener(_onPosition);
      widget.position.addListener(_onPosition);
    }
    _marks = _findMarks();
  }

  @override
  void dispose() {
    widget.position.removeListener(_onPosition);
    super.dispose();
  }

  void _onPosition() {
    final marks = _findMarks();
    if (marks == _marks) return;
    setState(() => _marks = marks);
    if (marks != null) _showWord();
  }

  ({TextRange sentence, TextRange? word})? _findMarks() {
    final position = widget.position.value;
    if (position == null) return null;
    final pieces = widget.line.pieces;
    final index = pieces.indexWhere((p) => p.part == position.part);
    if (index < 0) return null;

    // A sentence can have more parts, for example English, Arabic, English.
    final piece = pieces[index];
    final same = pieces.where((p) => p.sentence == piece.sentence);
    final sentence = TextRange(start: same.first.start, end: same.last.end);

    final word = position.word;
    if (word == null) return (sentence: sentence, word: null);
    // Some speech engines send strange places, so we check them.
    final start = piece.start + word.start;
    final end = piece.start + word.end;
    final isGood = word.start >= 0 && start < end && end <= piece.end;
    return (
      sentence: sentence,
      word: isGood ? TextRange(start: start, end: end) : null,
    );
  }

  void _showWord() {
    // The new text must be on the screen before we can measure it.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final marks = _marks;
      final paragraph = mounted ? _paragraph : null;
      if (marks == null || paragraph == null) return;
      // Without a word, scroll to the start of the sentence.
      final range = marks.word ??
          TextRange(start: marks.sentence.start, end: marks.sentence.start + 1);
      final boxes = paragraph.getBoxesForSelection(
        TextSelection(baseOffset: range.start, extentOffset: range.end),
      );
      if (boxes.isNotEmpty) {
        widget.onWordShown(paragraph, boxes.first.toRect());
      }
    });
  }

  void _onTap(TapUpDetails details) {
    final paragraph = _paragraph;
    if (paragraph == null) return;
    final place = paragraph.globalToLocal(details.globalPosition);
    final word = paragraph.getWordBoundary(
      paragraph.getPositionForOffset(place),
    );
    final boxes = paragraph.getBoxesForSelection(
      TextSelection(baseOffset: word.start, extentOffset: word.end),
    );
    // A tap on the empty space next to the text is not a tap on a word.
    if (!boxes.any((box) => box.toRect().inflate(4).contains(place))) return;
    for (final piece in widget.line.pieces) {
      // After the last piece that ends before the word comes our piece.
      if (word.start < piece.end) {
        final offset = word.start - piece.start;
        widget.onWordTap?.call(piece.part, offset < 0 ? 0 : offset);
        return;
      }
    }
  }

  List<InlineSpan> _spans() {
    final text = widget.line.text;
    final marks = _marks;
    if (marks == null) return _formatted(0, text.length);
    final (:sentence, :word) = marks;
    return [
      ..._formatted(0, sentence.start),
      TextSpan(
        style: widget.sentenceStyle,
        children: word == null
            ? _formatted(sentence.start, sentence.end)
            : [
                ..._formatted(sentence.start, word.start),
                TextSpan(
                  style: widget.wordStyle,
                  children: _formatted(word.start, word.end, widget.wordStyle),
                ),
                ..._formatted(word.end, sentence.end),
              ],
      ),
      ..._formatted(sentence.end, text.length),
    ];
  }

  // The text from [start] to [end], cut where a format starts or ends. The
  // style [on] wins over the formats, so the spoken word keeps its color.
  List<TextSpan> _formatted(int start, int end, [TextStyle? on]) {
    final text = widget.line.text;
    final formats = widget.formatStyles.isEmpty
        ? const <FormatRange>[]
        : [
            for (final f in widget.line.formats)
              if (f.start < end && f.end > start) f,
          ];
    if (formats.isEmpty) return [TextSpan(text: text.substring(start, end))];
    final cuts = {
      start,
      end,
      for (final f in formats) ...[max(f.start, start), min(f.end, end)],
    }.toList()
      ..sort();
    return [
      for (var i = 1; i < cuts.length; i++)
        TextSpan(
          text: text.substring(cuts[i - 1], cuts[i]),
          style: _styleAt(formats, cuts[i - 1])?.merge(on),
        ),
    ];
  }

  TextStyle? _styleAt(List<FormatRange> formats, int place) {
    TextStyle? style;
    for (final f in formats) {
      if (f.start > place || f.end <= place) continue;
      final own = widget.formatStyles[f.format];
      style = style?.merge(own) ?? own;
    }
    return style;
  }

  @override
  Widget build(BuildContext context) {
    var style = widget.style;
    if (MediaQuery.boldTextOf(context)) {
      style = style.merge(const TextStyle(fontWeight: FontWeight.bold));
    }
    final selection = SelectionContainer.maybeOf(context);
    final text = RichText(
      key: _textKey,
      text: TextSpan(style: style, children: _spans()),
      textDirection: widget.line.direction ?? Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      selectionRegistrar: selection,
      selectionColor: DefaultSelectionStyle.of(context).selectionColor ??
          DefaultSelectionStyle.defaultColor,
    );
    if (widget.onWordTap == null) return text;
    return GestureDetector(
      onTapUp: _onTap,
      // A screen reader would tap in the middle of the text, so skip it.
      excludeFromSemantics: true,
      child: text,
    );
  }
}
