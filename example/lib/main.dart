import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';

import 'chat/chat_page.dart';
import 'languages_page.dart';

void main() => runApp(
  MaterialApp(
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      colorScheme: ColorScheme.fromSeed(
        seedColor: Colors.indigo,
        surface: Colors.white,
        dynamicSchemeVariant: DynamicSchemeVariant.fidelity,
      ),
    ),
    home: const DemoPage(),
  ),
);

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final _readAlong = AiReadAlong()
    // The screen shows "SQL", and the voice says "sequel".
    ..sayAs = const [SayAs('SQL', 'sequel', language: 'en')];
  // Connects the text with the "back to the word" button of the play bar.
  final _textController = ReadAlongTextController();
  final _controller = TextEditingController(
    text:
        '# Learn Flutter\n\n'
        'Great question! Here are **4 tips** for learning Flutter:\n\n'
        '- **Build** small apps every week.\n'
        '- Read the *official* docs, and run `flutter doctor`.\n'
        '- Ask an AI, then test the answer.\n'
        '- Later, learn some SQL.\n\n'
        'Tap any word to read from there. The page scrolls by itself, so you '
        'can listen and relax. If you scroll away, it waits for you.\n\n'
        'In Arabic we say مرحبا بالعالم, and the voice changes for these two '
        'words.\n\n'
        'أهلا وسهلا بكم في هذا التطبيق.\n\n'
        '## Small steps\n\n'
        'Small steps are better than big plans. Write a little code every '
        'day, and fix one thing at a time. After a month, look back at your '
        'first app. You will be surprised.\n\n'
        '| Day | Minutes |\n|---|---|\n| Monday | 5 * 3 |\n'
        '| Friday | ~~10~~ 20 |\n\n'
        '> Read more at https://docs.flutter.dev/get-started\n\n'
        'That is all for today. Have fun!',
  );

  @override
  void dispose() {
    _readAlong.dispose(); // stops the voice when this screen closes
    _textController.dispose();
    _controller.dispose();
    super.dispose();
  }

  // Off = the Arabic text is shown, but the voice does not read it.
  bool _readArabic = true;
  VoiceMap get _voiceMap => VoiceMap(skip: {if (!_readArabic) Script.arabic});

  Future<void> _speak() {
    FocusScope.of(context).unfocus(); // close the keyboard
    return _showError(
      _readAlong.speakMarkdown(_controller.text, voiceMap: _voiceMap),
    );
  }

  Future<void> _speakStream() {
    FocusScope.of(context).unfocus();
    // The package speaks each sentence as soon as it is complete.
    return _showError(
      _readAlong.speakStream(
        _fakeAiAnswer(_controller.text),
        voiceMap: _voiceMap,
      ),
    );
  }

  // If the phone has no voice for the language, tell the user.
  Future<void> _showError(Future<void> reading) async {
    try {
      await reading;
    } on SpeechException catch (e) {
      await _showMessage(e);
    }
  }

  Future<void> _showMessage(SpeechException e) async {
    if (!mounted) return;
    var message = 'The voice does not work: ${e.message}';
    if (e.isVoiceMissing) {
      // The package has a ready dialog for this.
      final isReady = await showMissingVoiceDialog(
        context,
        readAlong: _readAlong,
        languageTag: e.languageTag!,
      );
      if (!isReady || !mounted) return;
      message = 'The voice is ready. Press Speak again.';
    }
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // Shows the English voices that work offline. The user takes one.
  Future<void> _chooseVoice() async {
    final all = await _readAlong.voices(language: 'en');
    if (!mounted) return;
    final voice = await showModalBottomSheet<PhoneVoice>(
      context: context,
      builder: (context) => ListView(
        children: [
          for (final v in all)
            if (v.isInstalled && !v.needsInternet)
              ListTile(
                title: Text(v.name),
                subtitle: Text('${v.languageTag}, quality ${v.quality}'),
                onTap: () => Navigator.pop(context, v),
              ),
        ],
      ),
    );
    if (voice != null) _readAlong.setVoice('en-US', voice.id);
  }

  // More examples: a chat with BLoC in lib/chat, and a page with 10 languages.
  void _open(Widget page) {
    unawaited(_readAlong.pause());
    unawaited(
      Navigator.push(context, MaterialPageRoute<void>(builder: (_) => page)),
    );
  }

  // Pretends to be an AI: sends the text word by word, slowly.
  Stream<String> _fakeAiAnswer(String text) async* {
    // Split after every space or new line, so each piece is one word.
    for (final piece in text.split(RegExp(r'(?<=\s)'))) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      yield piece;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Demo'),
        actions: [
          TextButton(onPressed: _chooseVoice, child: const Text('Voice')),
          TextButton(
            onPressed: () => _open(const LanguagesPage()),
            child: const Text('Languages'),
          ),
          TextButton(
            onPressed: () => _open(const ChatPage()),
            child: const Text('AI chat'),
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              // Scroll, or tap next to the text field, to close the keyboard.
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  TextField(
                    controller: _controller,
                    minLines: 4,
                    maxLines: 6,
                    onTapOutside: (_) => FocusScope.of(context).unfocus(),
                    decoration: const InputDecoration(
                      border: OutlineInputBorder(),
                      labelText: 'AI answer (Markdown)',
                    ),
                  ),
                  SwitchListTile(
                    title: const Text('Read Arabic aloud'),
                    contentPadding: EdgeInsets.zero,
                    value: _readArabic,
                    onChanged: (value) => setState(() => _readArabic = value),
                  ),
                  const SizedBox(height: 8),
                  // Shows what the voice reads, and highlights the spoken word.
                  ReadAlongText(
                    readAlong: _readAlong,
                    voiceMap: _voiceMap,
                    controller: _textController,
                    style: Theme.of(context).textTheme.titleLarge,
                    onError: _showMessage,
                  ),
                ],
              ),
            ),
          ),
          // The buttons stay on the screen while the text scrolls. They are in
          // the body, so the keyboard moves them up and does not hide them.
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.all(8),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // The ready play bar of the package.
                  ReadAlongPlayBar(
                    readAlong: _readAlong,
                    textController: _textController,
                    onPlay: _speak,
                    onError: _showMessage,
                  ),
                  // Wrap puts the buttons on a second line if the phone is narrow.
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 8,
                    children: [
                      FilledButton(
                        onPressed: _speak,
                        child: const Text('Speak'),
                      ),
                      FilledButton.tonal(
                        onPressed: _speakStream,
                        child: const Text('Stream'),
                      ),
                      OutlinedButton(
                        onPressed: _readAlong.stop,
                        child: const Text('Stop'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
