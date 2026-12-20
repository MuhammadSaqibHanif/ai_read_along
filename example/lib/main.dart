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
        '- Ask an AI, then test the answer.',
  );

  String _spoken = ''; // the cleaned text that is being read
  int _start = -1; // the word being spoken now (-1 = none)
  int _end = -1;
  final _subs = <StreamSubscription<Object?>>[];

  @override
  void initState() {
    super.initState();
    // Android tells us which word is spoken; we remember it and redraw.
    _subs.add(
      _readAlong.wordRanges.listen((r) {
        setState(() {
          _start = r.start;
          _end = r.end;
        });
      }),
    );
    // When the voice finishes, remove the highlight.
    _subs.add(
      _readAlong.done.listen((_) {
        setState(() {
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
    _controller.dispose();
    super.dispose();
  }

  void _speak() {
    // Brain first (clean Markdown), then the mouth (speak).
    final clean = const TextCleaner().clean(_controller.text);
    setState(() {
      _spoken = clean;
      _start = -1;
      _end = -1;
    });
    _readAlong.speak(clean);
  }

  // Cut the text in 3 pieces: before the word, the word, after the word.
  Widget _highlighted(BuildContext context) {
    final style = Theme.of(context).textTheme.titleLarge;
    if (_start < 0 || _end > _spoken.length || _start >= _end) {
      return Text(_spoken, style: style);
    }
    return Text.rich(
      TextSpan(
        style: style,
        children: [
          TextSpan(text: _spoken.substring(0, _start)),
          TextSpan(
            text: _spoken.substring(_start, _end),
            style: const TextStyle(
              backgroundColor: Colors.yellow,
              fontWeight: FontWeight.bold,
            ),
          ),
          TextSpan(text: _spoken.substring(_end)),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ai_read_along')),
      body: Padding(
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
            Row(
              children: [
                FilledButton(onPressed: _speak, child: const Text('Speak')),
                const SizedBox(width: 12),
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
