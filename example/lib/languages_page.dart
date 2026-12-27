import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';

/// One greeting in ten languages. Each line has its own voice.
class LanguagesPage extends StatefulWidget {
  const LanguagesPage({super.key, this.readAlong});

  /// For tests. Without it, the page makes its own reader.
  final AiReadAlong? readAlong;

  // The name for the screen, the language of the voice, and the text.
  static const greetings = [
    ('English', 'en-US', Script.latin, 'Hello, how are you?'),
    ('Chinese', 'zh-CN', Script.chinese, '你好，你好吗？'),
    ('Hindi', 'hi-IN', Script.devanagari, 'नमस्ते, आप कैसे हैं?'),
    ('Spanish', 'es-ES', Script.latin, 'Hola, ¿cómo estás?'),
    ('Arabic', 'ar', Script.arabic, 'مرحبا، كيف حالك؟'),
    ('French', 'fr-FR', Script.latin, 'Bonjour, comment allez-vous ?'),
    ('Portuguese', 'pt-BR', Script.latin, 'Olá, como você está?'),
    ('Russian', 'ru-RU', Script.cyrillic, 'Привет, как дела?'),
    ('Urdu', 'ur-PK', Script.arabic, 'سلام، آپ کیسے ہیں؟'),
    ('German', 'de-DE', Script.latin, 'Hallo, wie geht es dir?'),
  ];

  // Spanish, French and German have the same letters, so the package cannot
  // see which language it is. Here every part says it: the language tag.
  static final parts = [
    for (final (name, tag, script, text) in greetings) ...[
      // The name is on the screen, but the voice does not read it.
      Words.silent(name, script, tag, '\n\n', [
        (start: 0, end: name.length, format: TextFormat.bold),
      ]),
      const Pause(Duration(milliseconds: 200)),
      Words(text, script, tag, '\n'),
    ],
  ];

  @override
  State<LanguagesPage> createState() => _LanguagesPageState();
}

class _LanguagesPageState extends State<LanguagesPage> {
  late final _readAlong = widget.readAlong ?? AiReadAlong();
  final _textController = ReadAlongTextController();

  // If the phone has no voice for one language, go on with the next one.
  static const _voiceMap = VoiceMap(skipMissingVoices: true);

  @override
  void dispose() {
    unawaited(_readAlong.dispose()); // stops the voice
    _textController.dispose();
    super.dispose();
  }

  Future<void> _play() async {
    try {
      await _readAlong.speakParts(LanguagesPage.parts, voiceMap: _voiceMap);
    } on SpeechException catch (e) {
      _showError(e);
    }
  }

  void _showError(SpeechException e) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('A voice does not work: ${e.message}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Hello in 10 languages')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: ReadAlongText(
                  readAlong: _readAlong,
                  parts: LanguagesPage.parts,
                  voiceMap: _voiceMap,
                  controller: _textController,
                  paragraphSpacing: 10,
                  style: const TextStyle(fontSize: 21, height: 1.4),
                  formatStyles: {
                    TextFormat.bold: TextStyle(
                      fontSize: 13,
                      color: colors.primary,
                    ),
                  },
                  onError: _showError,
                ),
              ),
            ),
            Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: colors.primaryContainer,
                borderRadius: BorderRadius.circular(28),
              ),
              child: ReadAlongPlayBar(
                readAlong: _readAlong,
                textController: _textController,
                color: colors.onPrimaryContainer,
                onPlay: _play,
                onError: _showError,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
