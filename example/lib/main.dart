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
    text: 'Hello **world**! This is my first package speaking.',
  );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('ai_read_along')),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          children: [
            TextField(controller: _controller, maxLines: 4),
            const SizedBox(height: 16),
            Row(
              children: [
                FilledButton(
                  // Brain first (clean the Markdown), then the mouth (speak).
                  onPressed: () => _readAlong.speak(
                    const TextCleaner().clean(_controller.text),
                  ),
                  child: const Text('Speak'),
                ),
                const SizedBox(width: 12),
                OutlinedButton(
                  onPressed: _readAlong.stop,
                  child: const Text('Stop'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
