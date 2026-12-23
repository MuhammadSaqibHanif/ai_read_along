import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/material.dart';

void main() => runApp(const MaterialApp(home: DemoPage()));

class DemoPage extends StatefulWidget {
  const DemoPage({super.key});

  @override
  State<DemoPage> createState() => _DemoPageState();
}

class _DemoPageState extends State<DemoPage> {
  final _readAlong = AiReadAlong();
  final _controller = TextEditingController(
    text:
        'Great question! Here are **3 tips** for learning Flutter:\n\n'
        '- Build small apps every week.\n'
        '- Read the official docs.\n'
        '- Ask an AI, then test the answer.\n\n'
        'In Arabic we say: مرحبا بالعالم',
  );

  // The parts we are reading (Words and Pause).
  List<SpeechPart> _parts = const [];
  int _activePart = -1; // which part is speaking now (-1 = none)
  int _start = -1; // the word inside that part (-1 = none)
  int _end = -1;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    // partRanges tells us the part AND the word inside it.
    // With a stream, new parts arrive while we speak, so we read the
    // newest list from the package every time.
    _subs.add(
      _readAlong.partRanges.listen((r) {
        setState(() {
          _parts = _readAlong.parts;
          _activePart = r.part;
          _start = r.start;
          _end = r.end;
        });
      }),
    );
    // With a stream, a new sentence is added as soon as it is complete,
    // before the voice reaches it. Show it right away.
    _subs.add(
      _readAlong.partsChanged.listen((_) {
        setState(() => _parts = _readAlong.parts);
      }),
    );
    // When reading ends, remove the highlight.
    _subs.add(
      _readAlong.done.listen((_) {
        setState(() {
          _activePart = -1;
          _start = -1;
          _end = -1;
        });
      }),
    );
  }

  @override
  void dispose() {
    for (final sub in _subs) {
      sub.cancel();
    }
    _readAlong.dispose(); // stops the voice when this screen closes
    _controller.dispose();
    super.dispose();
  }

  void _clearScreen() {
    setState(() {
      _parts = const [];
      _activePart = -1;
      _start = -1;
      _end = -1;
    });
  }

  Future<void> _speak() async {
    // Brain: clean the Markdown, then cut into parts with a script each.
    final clean = const TextCleaner().clean(_controller.text);
    final parts = await const Segmenter().segmentAsync(clean);
    if (!mounted) return;
    _clearScreen();
    setState(() => _parts = parts);
    // Mouth: one part after another, each with the voice of its script.
    await _showError(_readAlong.speakParts(parts));
  }

  // If the phone has no voice for the language, tell the user.
  Future<void> _showError(Future<void> reading) async {
    try {
      await reading;
    } on SpeechException catch (e) {
      if (!mounted) return;
      final message = switch (e.error) {
        SpeechError.voiceNotInstalled =>
          'Please download the voice for ${e.languageTag} in the settings.',
        SpeechError.languageNotSupported =>
          'This phone has no voice for ${e.languageTag}.',
        _ => 'The voice does not work: ${e.message}',
      };
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
    }
  }

  // Pretends to be an AI: sends the text word by word, slowly.
  Stream<String> _fakeAiAnswer(String text) async* {
    // Split after every space or new line, so each piece is one word.
    for (final piece in text.split(RegExp(r'(?<=\s)'))) {
      await Future<void>.delayed(const Duration(milliseconds: 120));
      yield piece;
    }
  }

  Future<void> _speakStream() async {
    _clearScreen();
    // The package speaks each sentence as soon as it is complete.
    await _showError(_readAlong.speakStream(_fakeAiAnswer(_controller.text)));
  }

  // Draw all Words parts; only the active one gets a yellow word.
  Widget _highlighted(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge;
    final spans = <InlineSpan>[];
    for (var i = 0; i < _parts.length; i++) {
      final part = _parts[i];
      if (part is! Words) continue;
      final text = part.text;
      final active =
          i == _activePart &&
          _start >= 0 &&
          _start < _end &&
          _end <= text.length;
      if (active) {
        spans.add(TextSpan(text: text.substring(0, _start)));
        spans.add(
          TextSpan(
            text: text.substring(_start, _end),
            style: const TextStyle(
              backgroundColor: Colors.yellow,
              fontWeight: FontWeight.bold,
            ),
          ),
        );
        spans.add(TextSpan(text: text.substring(_end)));
      } else {
        spans.add(TextSpan(text: text));
      }
      spans.add(const TextSpan(text: ' '));
    }
    return Text.rich(TextSpan(style: style, children: spans));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ai_read_along')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TextField(
              controller: _controller,
              minLines: 6,
              maxLines: 8,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                labelText: 'AI answer (Markdown)',
              ),
            ),
            const SizedBox(height: 16),
            // Wrap puts the buttons on a second line if the phone is narrow.
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                FilledButton(onPressed: _speak, child: const Text('Speak')),
                FilledButton.tonal(
                  onPressed: _speakStream,
                  child: const Text('Stream'),
                ),
                OutlinedButton(
                  onPressed: _readAlong.pause,
                  child: const Text('Pause'),
                ),
                OutlinedButton(
                  onPressed: () => _showError(_readAlong.resume()),
                  child: const Text('Resume'),
                ),
                OutlinedButton(
                  onPressed: _readAlong.stop,
                  child: const Text('Stop'),
                ),
              ],
            ),
            const SizedBox(height: 24),
            _highlighted(context),
          ],
        ),
      ),
    );
  }
}
