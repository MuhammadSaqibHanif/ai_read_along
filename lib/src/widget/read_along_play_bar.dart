import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import '../../ai_read_along.dart';
import 'speech_errors.dart';

/// The names of the buttons in [ReadAlongPlayBar], for screen readers.
/// Change them for your language.
class ReadAlongPlayBarTexts {
  /// Creates the texts. The defaults are English.
  const ReadAlongPlayBarTexts({
    this.play = 'Play',
    this.pause = 'Pause',
    this.next = 'Next sentence',
    this.previous = 'Previous sentence',
    this.speed = 'Speed',
    this.showWord = 'Back to the current word',
  });

  /// Starts the reading, or goes on after a pause.
  final String play;

  /// Pauses the reading.
  final String pause;

  /// Jumps to the next sentence.
  final String next;

  /// Jumps to the sentence before.
  final String previous;

  /// Changes the speed.
  final String speed;

  /// Scrolls back to the spoken word.
  final String showWord;
}

/// A ready bar with buttons: play or pause, next and previous sentence, speed.
///
/// ```dart
/// ReadAlongPlayBar(
///   readAlong: readAlong,
///   onPlay: () => readAlong.speakMarkdown(answer),
/// )
/// ```
///
/// Put it at a place that does not scroll, for example at the bottom of the
/// page. With a [textController] it also has a button that scrolls back to the
/// spoken word.
class ReadAlongPlayBar extends StatelessWidget {
  /// Creates the bar.
  const ReadAlongPlayBar({
    super.key,
    required this.readAlong,
    required this.onPlay,
    this.textController,
    this.speeds = const [0.75, 1, 1.25, 1.5, 2],
    this.color,
    this.texts = const ReadAlongPlayBarTexts(),
    this.onError,
  });

  /// The reader that the buttons control.
  final AiReadAlong readAlong;

  /// Starts your text. Called when the user presses play and nothing is paused.
  final VoidCallback onPlay;

  /// The controller of your [ReadAlongText]. If you give it, a button appears
  /// when the user has scrolled away from the spoken word.
  final ReadAlongTextController? textController;

  /// The speeds behind the speed button. Each tap takes the next one. With an
  /// empty list there is no speed button.
  final List<double> speeds;

  /// The color of the buttons. The default is the color of the text around it.
  final Color? color;

  /// The names of the buttons, for screen readers.
  final ReadAlongPlayBarTexts texts;

  /// Called if the phone cannot speak after a tap on resume, next or previous.
  final void Function(SpeechException error)? onError;

  void _run(Future<void> reading) => unawaited(
        handleSpeechErrors(
          reading,
          onError: onError,
          action: 'after a tap on the play bar',
        ),
      );

  @override
  Widget build(BuildContext context) {
    // By name, because widgets.dart of Flutter 3.24 does not know Brightness.
    final isDarkPhone = MediaQuery.platformBrightnessOf(context).name == 'dark';
    final color = this.color ??
        DefaultTextStyle.of(context).style.color ??
        (isDarkPhone ? const Color(0xFFF2F2F2) : const Color(0xFF1C1C1E));
    final textController = this.textController;
    // Players look the same in every language, also in Arabic.
    return Directionality(
      textDirection: TextDirection.ltr,
      child: ValueListenableBuilder(
        valueListenable: readAlong.state,
        builder: (context, state, _) {
          final isPaused = state == ReadAlongState.paused;
          final canMove = state.isReading || isPaused;
          // Every button can get smaller, for a very small place. In a place
          // without a limit, for example in a Row, all have their full size.
          return LimitedBox(
            maxWidth: 5 * _Button.size,
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Flexible(
                  child: speeds.isEmpty
                      ? const SizedBox(width: _Button.size)
                      : _SpeedButton(
                          readAlong: readAlong,
                          speeds: speeds,
                          label: texts.speed,
                          color: color,
                        ),
                ),
                Flexible(
                  flex: 3,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: _Button(
                          label: texts.previous,
                          onTap: canMove
                              ? () => _run(readAlong.previousSentence())
                              : null,
                          child: _Icon(_Sign.previous, color, 24),
                        ),
                      ),
                      Flexible(
                        child: _Button(
                          label: state.isReading ? texts.pause : texts.play,
                          onTap: state.isReading
                              ? readAlong.pause
                              : isPaused
                                  ? () => _run(readAlong.resume())
                                  : onPlay,
                          child: _Icon(
                            state.isReading ? _Sign.pause : _Sign.play,
                            color,
                            36,
                          ),
                        ),
                      ),
                      Flexible(
                        child: _Button(
                          label: texts.next,
                          onTap: canMove
                              ? () => _run(readAlong.nextSentence())
                              : null,
                          child: _Icon(_Sign.next, color, 24),
                        ),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: textController == null
                      ? const SizedBox(width: _Button.size)
                      : ValueListenableBuilder(
                          valueListenable: textController.isWordVisible,
                          builder: (context, isVisible, _) => isVisible
                              ? const SizedBox(width: _Button.size)
                              : _Button(
                                  label: texts.showWord,
                                  onTap: textController.showWord,
                                  child: _Icon(_Sign.word, color, 24),
                                ),
                        ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SpeedButton extends StatefulWidget {
  const _SpeedButton({
    required this.readAlong,
    required this.speeds,
    required this.label,
    required this.color,
  });

  final AiReadAlong readAlong;
  final List<double> speeds;
  final String label;
  final Color color;

  @override
  State<_SpeedButton> createState() => _SpeedButtonState();
}

class _SpeedButtonState extends State<_SpeedButton> {
  void _next() {
    final now = widget.readAlong.speed;
    final sorted = [...widget.speeds]..sort();
    setState(() {
      widget.readAlong.speed =
          sorted.firstWhere((s) => s > now, orElse: () => sorted.first);
    });
  }

  @override
  Widget build(BuildContext context) {
    // 1.0 is "1x", and 1.25 stays "1.25x".
    final speed = '${widget.readAlong.speed}'.replaceFirst(RegExp(r'\.0$'), '');
    return _Button(
      label: '${widget.label} $speed',
      onTap: _next,
      child: Text(
        '${speed}x',
        maxLines: 1,
        style: TextStyle(
          color: widget.color,
          fontSize: 16,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

// A round place for one icon, big enough for every finger.
class _Button extends StatefulWidget {
  const _Button({
    required this.label,
    required this.onTap,
    required this.child,
  });

  static const double size = 56;

  final String label;
  final VoidCallback? onTap; // null = the button does not work now
  final Widget child;

  @override
  State<_Button> createState() => _ButtonState();
}

class _ButtonState extends State<_Button> {
  bool _isPressed = false;

  void _press(bool value) => setState(() => _isPressed = value);

  @override
  Widget build(BuildContext context) {
    final isOn = widget.onTap != null;
    return Semantics(
      container: true,
      button: true,
      enabled: isOn,
      label: widget.label,
      onTap: widget.onTap,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onTapDown: isOn ? (_) => _press(true) : null,
        onTapUp: isOn ? (_) => _press(false) : null,
        onTapCancel: isOn ? () => _press(false) : null,
        child: Opacity(
          opacity: !isOn
              ? 0.35
              : _isPressed
                  ? 0.5
                  : 1,
          child: SizedBox(
            width: _Button.size,
            height: _Button.size,
            child: Center(
              child: FittedBox(fit: BoxFit.scaleDown, child: widget.child),
            ),
          ),
        ),
      ),
    );
  }
}

enum _Sign { play, pause, next, previous, word }

// We draw the icons, because the package does not use Material or Cupertino.
class _Icon extends StatelessWidget {
  const _Icon(this.sign, this.color, this.size);

  final _Sign sign;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => CustomPaint(
        size: Size.square(size),
        painter: _SignPainter(sign, color),
      );
}

class _SignPainter extends CustomPainter {
  const _SignPainter(this.sign, this.color);

  final _Sign sign;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    // All numbers below are for a field of 24 x 24.
    canvas.scale(size.width / 24);
    final paint = Paint()..color = color;
    switch (sign) {
      case _Sign.play:
        _triangle(canvas, paint, 7, 20);
      case _Sign.pause:
        _bar(canvas, paint, 6);
        _bar(canvas, paint, 14);
      case _Sign.next:
        _triangle(canvas, paint, 4, 15);
        _bar(canvas, paint, 16);
      case _Sign.previous:
        // "next", seen in a mirror.
        canvas
          ..translate(24, 0)
          ..scale(-1, 1);
        _triangle(canvas, paint, 4, 15);
        _bar(canvas, paint, 16);
      case _Sign.word:
        // A target, like "my place" on a map.
        canvas.drawCircle(const Offset(12, 12), 3.5, paint);
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2;
        canvas.drawCircle(const Offset(12, 12), 8, paint);
        for (var i = 0; i < 4; i++) {
          final way = Offset.fromDirection(i * math.pi / 2);
          const middle = Offset(12, 12);
          canvas.drawLine(middle + way * 8, middle + way * 11.5, paint);
        }
    }
  }

  void _triangle(Canvas canvas, Paint paint, double left, double right) =>
      canvas.drawPath(
        Path()
          ..moveTo(left, 5)
          ..lineTo(right, 12)
          ..lineTo(left, 19)
          ..close(),
        paint,
      );

  void _bar(Canvas canvas, Paint paint, double left) =>
      canvas.drawRect(Rect.fromLTWH(left, 5, 4, 14), paint);

  @override
  bool shouldRepaint(_SignPainter old) =>
      old.sign != sign || old.color != color;
}
