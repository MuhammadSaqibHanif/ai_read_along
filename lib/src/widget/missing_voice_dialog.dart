import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../../ai_read_along.dart';
import '../text/language_name.dart';

/// The words in [showMissingVoiceDialog]. Change them for your language.
///
/// `{language}` becomes the name of the language.
class MissingVoiceTexts {
  /// Creates the texts. The defaults are English.
  const MissingVoiceTexts({
    this.title = 'Voice is missing',
    this.needsDownload = 'To read this text, your phone must first download '
        'the voice for {language}. Press Download, then choose {language} in '
        'the list.',
    this.waiting = 'Choose {language} in the list and download it. This '
        'message closes when the voice is ready.',
    this.androidSteps = 'Open the settings of your phone, search for '
        '"text-to-speech", and download the voice for {language}.',
    this.notSupported = 'Your phone has no voice for {language}.',
    this.iosSteps = 'You can look for one in Settings > Accessibility > '
        'Read & Speak > Voices. On an older iPhone it is under Spoken Content.',
    this.download = 'Download',
    this.close = 'Not now',
  });

  /// The title of the dialog.
  final String title;

  /// The phone knows the language, but its voice is not downloaded.
  final String needsDownload;

  /// The user has opened the download screen.
  final String waiting;

  /// The download screen did not open, so the user must find it.
  final String androidSteps;

  /// The phone has no voice for the language.
  final String notSupported;

  /// Comes after [notSupported] on an iPhone.
  final String iosSteps;

  /// The button that opens the download screen.
  final String download;

  /// The button that closes the dialog.
  final String close;
}

/// Helps the user to get a missing voice.
///
/// On Android it opens the download screen. An iPhone does not allow this, so
/// there it tells the user where to look. When the voice is ready, the dialog
/// closes by itself.
///
/// Returns true if the voice is ready now. If it is ready from the start, no
/// dialog is shown.
///
/// ```dart
/// try {
///   await readAlong.speak(text, languageTag: 'ur-PK');
/// } on SpeechException catch (e) {
///   if (!e.isVoiceMissing || !context.mounted) rethrow;
///   final isReady = await showMissingVoiceDialog(
///     context,
///     readAlong: readAlong,
///     languageTag: e.languageTag!,
///   );
///   if (isReady) await readAlong.speak(text, languageTag: 'ur-PK');
/// }
/// ```
///
/// [languageName] is the name that the user reads. Without it, the dialog
/// takes the English name of [languageTag]. [brightness] is light or dark.
/// Without it, the dialog looks like the phone. [buttonColor] is the color of
/// the buttons, and [textStyle] can change the font.
///
/// Throws a [SpeechException] if the phone has no speech engine.
Future<bool> showMissingVoiceDialog(
  BuildContext context, {
  required AiReadAlong readAlong,
  required String languageTag,
  String? languageName,
  MissingVoiceTexts texts = const MissingVoiceTexts(),
  Brightness? brightness,
  Color? buttonColor,
  TextStyle? textStyle,
}) async {
  final status = await readAlong.voiceStatus(languageTag);
  if (status == VoiceStatus.ready) return true;
  if (!context.mounted) return false;
  final isReady = await showGeneralDialog<bool>(
    context: context,
    barrierDismissible: true,
    barrierLabel: texts.close,
    pageBuilder: (context, _, __) => _MissingVoiceDialog(
      readAlong: readAlong,
      languageTag: languageTag,
      languageName: languageName ?? languageNameOf(languageTag),
      canDownload: status == VoiceStatus.needsDownload,
      texts: texts,
      brightness: brightness,
      buttonColor: buttonColor,
      textStyle: textStyle,
    ),
  );
  return isReady ?? false;
}

enum _Step { askDownload, waiting, androidSteps, notSupported }

class _MissingVoiceDialog extends StatefulWidget {
  const _MissingVoiceDialog({
    required this.readAlong,
    required this.languageTag,
    required this.languageName,
    required this.canDownload,
    required this.texts,
    required this.brightness,
    required this.buttonColor,
    required this.textStyle,
  });

  final AiReadAlong readAlong;
  final String languageTag;
  final String languageName;
  final bool canDownload;
  final MissingVoiceTexts texts;
  final Brightness? brightness;
  final Color? buttonColor;
  final TextStyle? textStyle;

  @override
  State<_MissingVoiceDialog> createState() => _MissingVoiceDialogState();
}

class _MissingVoiceDialogState extends State<_MissingVoiceDialog>
    with WidgetsBindingObserver {
  late var _step = widget.canDownload ? _Step.askDownload : _Step.notSupported;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  // The user comes back from the settings.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(_closeIfReady());
  }

  Future<void> _closeIfReady() async {
    try {
      final status = await widget.readAlong.voiceStatus(widget.languageTag);
      if (status == VoiceStatus.ready) _close(true);
    } on SpeechException {
      // We cannot ask now. The user can still close the dialog.
    }
  }

  void _close(bool isReady) {
    // Not when the user has closed it already: that would close the page.
    if (!mounted || !(ModalRoute.of(context)?.isCurrent ?? false)) return;
    Navigator.of(context).pop(isReady);
  }

  Future<void> _download() async {
    var opened = false;
    try {
      opened = await widget.readAlong.openVoiceDownload();
    } on SpeechException {
      // Then the user has to find the screen.
    }
    if (!mounted) return;
    setState(() => _step = opened ? _Step.waiting : _Step.androidSteps);
    // The download can end after the user is back, so we ask again and again.
    _timer ??= Timer.periodic(
      const Duration(seconds: 2),
      (_) => _closeIfReady(),
    );
  }

  String get _message {
    final texts = widget.texts;
    final text = switch (_step) {
      _Step.askDownload => texts.needsDownload,
      _Step.waiting => texts.waiting,
      _Step.androidSteps => texts.androidSteps,
      _Step.notSupported => defaultTargetPlatform == TargetPlatform.iOS
          ? '${texts.notSupported}\n\n${texts.iosSteps}'
          : texts.notSupported,
    };
    return text.replaceAll('{language}', widget.languageName);
  }

  @override
  Widget build(BuildContext context) {
    final brightness =
        widget.brightness ?? MediaQuery.platformBrightnessOf(context);
    final isDark = brightness == Brightness.dark;
    final color = isDark ? const Color(0xFFF2F2F2) : const Color(0xFF1C1C1E);
    final buttonColor = widget.buttonColor ??
        (isDark ? const Color(0xFF8AB4F8) : const Color(0xFF0B57D0));
    final style = TextStyle(
      color: color,
      fontSize: 16,
      height: 1.4,
      decoration: TextDecoration.none,
      fontWeight: FontWeight.normal,
    ).merge(widget.textStyle);
    final bold = style.copyWith(fontWeight: FontWeight.w600);

    return SafeArea(
      child: Center(
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.fromLTRB(24, 24, 12, 12),
          constraints: const BoxConstraints(maxWidth: 400),
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF2C2C2E) : const Color(0xFFFFFFFF),
            borderRadius: const BorderRadius.all(Radius.circular(20)),
          ),
          // Do not mix our text with the default text of the app: on top of a
          // Material page this is a typewriter font.
          child: DefaultTextStyle(
            style: style,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              explicitChildNodes: true,
              label: widget.texts.title,
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(widget.texts.title,
                        style: bold.copyWith(fontSize: 20)),
                    const SizedBox(height: 12),
                    Padding(
                      padding: const EdgeInsetsDirectional.only(end: 12),
                      child: Text(_message, style: style),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      alignment: WrapAlignment.end,
                      children: [
                        _Button(
                          text: widget.texts.close,
                          style: bold.copyWith(color: buttonColor),
                          onTap: () => _close(false),
                        ),
                        if (_step == _Step.askDownload ||
                            _step == _Step.waiting)
                          _Button(
                            text: widget.texts.download,
                            style: bold.copyWith(color: buttonColor),
                            onTap: _download,
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _Button extends StatelessWidget {
  const _Button({required this.text, required this.style, required this.onTap});

  final String text;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: Container(
            // Big enough for every finger.
            constraints: const BoxConstraints(minHeight: 48, minWidth: 64),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            child: Text(text, style: style, textAlign: TextAlign.center),
          ),
        ),
      );
}
