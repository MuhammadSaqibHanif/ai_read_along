import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

const _noArabic = VoiceMap(skip: {Script.arabic});

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHost host;
  late AiReadAlong readAlong;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
  });

  // Ends the text that is spoken now, then waits for the next one.
  Future<void> finish(WidgetTester tester, [Duration? wait]) async {
    readAlong.onDone(host.id);
    await tester.pump();
    if (wait != null) await tester.pump(wait);
  }

  testWidgets('nothing is skipped by default', (tester) async {
    unawaited(readAlong.speakMarkdown('We say مرحبا here.'));
    await tester.pump();
    await finish(tester);
    expect(host.texts, ['We say', 'مرحبا']);
    unawaited(readAlong.stop());
  });

  testWidgets('Arabic in a sentence is not read, but stays in parts',
      (tester) async {
    unawaited(
      readAlong.speakMarkdown('We say مرحبا here.', voiceMap: _noArabic),
    );
    await tester.pump();
    await finish(tester);
    expect(host.texts, ['We say', 'here.']);
    expect(readAlong.currentPart, 2);
    expect((readAlong.parts[1] as Words).text, 'مرحبا');
    unawaited(readAlong.stop());
  });

  testWidgets('a skipped sentence does not leave two pauses', (tester) async {
    unawaited(
      readAlong.speakMarkdown(
        'One.\n\nمرحبا بالعالم.\n\nTwo.',
        voiceMap: _noArabic,
      ),
    );
    await tester.pump();
    // Wait for one paragraph pause only.
    await finish(tester, TextSplitter.paragraphPause);
    expect(host.texts, ['One.', 'Two.']);
    unawaited(readAlong.stop());
  });

  testWidgets('keeps the pause after a sentence that ends in Arabic',
      (tester) async {
    unawaited(
      readAlong.speakMarkdown('We say مرحبا\n\nTwo.', voiceMap: _noArabic),
    );
    await tester.pump();
    await finish(tester);
    expect(host.texts, ['We say']); // still in the pause
    await tester.pump(TextSplitter.paragraphPause);
    expect(host.texts, ['We say', 'Two.']);
    unawaited(readAlong.stop());
  });

  testWidgets('a text with only Arabic ends at once', (tester) async {
    var ended = false;
    var dones = 0;
    final sub = readAlong.done.listen((_) => dones++);
    unawaited(
      readAlong
          .speakMarkdown('مرحبا. مرحبا.', voiceMap: _noArabic)
          .then((_) => ended = true),
    );
    await tester.pump();
    expect(host.texts, isEmpty);
    expect(ended, isTrue);
    expect(dones, 1);
    unawaited(sub.cancel());
  });

  testWidgets('a part with its own language is always read', (tester) async {
    unawaited(
      readAlong.speakParts(
        const [
          Words('اردو', Script.arabic, 'ur-PK'),
          Words('عربي', Script.arabic),
        ],
        voiceMap: _noArabic,
      ),
    );
    await tester.pump();
    await finish(tester);
    expect(host.texts, ['اردو']);
  });

  testWidgets('works in a stream, and from a skipped part', (tester) async {
    final chunks = StreamController<String>();
    unawaited(readAlong.speakStream(chunks.stream, voiceMap: _noArabic));
    chunks.add('مرحبا. One. ');
    await tester.pump();
    expect(host.texts, ['One.']);
    unawaited(readAlong.speakFrom(0, offset: 2));
    await tester.pump();
    expect(host.texts, ['One.', 'One.']); // from the start of "One."
    unawaited(readAlong.stop());
    unawaited(chunks.close());
  });
}
