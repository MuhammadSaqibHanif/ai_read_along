import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/text/sentence_starts.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHost host;
  late AiReadAlong readAlong;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
  });
  tearDown(() => readAlong.dispose());

  Future<void> read(String text, {VoiceMap map = const VoiceMap()}) async {
    readAlong.speakMarkdown(text, voiceMap: map).ignore();
    await pumpEventQueue();
  }

  Future<void> next() async {
    readAlong.nextSentence().ignore();
    await pumpEventQueue();
  }

  Future<void> previous() async {
    readAlong.previousSentence().ignore();
    await pumpEventQueue();
  }

  const text = 'The first one. The second one. The third one.';

  test('sentence starts inside one text', () {
    expect(
        laterSentenceStarts('Hi.  You! Dr. Ali is here.\n- a\n'), [5, 10, 27]);
    expect(laterSentenceStarts('One sentence.'), isEmpty);
    expect(laterSentenceStarts(''), isEmpty);
    expect(endsSentence('Hi. '), isTrue);
    expect(endsSentence('Hi'), isFalse);
  });

  group('nextSentence', () {
    test('jumps, and does nothing at the last sentence', () async {
      await read(text);
      await next();
      await next();
      await next();
      expect(host.texts, [
        'The first one.',
        'The second one.',
        'The third one.',
      ]);
      expect(readAlong.state.value, ReadAlongState.speaking);
    });

    test('works during the silence between two sentences', () async {
      await read(text);
      readAlong.onDone(host.id);
      await pumpEventQueue();
      await next();
      expect(host.texts.last, 'The second one.');
      expect(host.texts, hasLength(2));
    });

    test('a sentence with two languages is one sentence', () async {
      await read('We say مرحبا to all. The next one.');
      await next();
      expect(host.texts.last, 'The next one.');
    });

    test('works in one long text of speak()', () async {
      readAlong.speak(text).ignore();
      await pumpEventQueue();
      await next();
      expect(host.texts.last, 'The second one. The third one.');
      // The place of a word is still the place in the whole text.
      final words = expectLater(
        readAlong.wordRanges,
        emits((start: 19, end: 25)),
      );
      readAlong.onWordRange(host.id, 4, 10);
      await words;
    });

    test('jumps over text that is not read', () async {
      const map = VoiceMap(skip: {Script.arabic});
      await read('The first one. مرحبا بالعالم. The last one.', map: map);
      await next();
      expect(host.texts.last, 'The last one.');
      await previous();
      expect(host.texts.last, 'The first one.');
    });

    test('waits in a stream until the next sentence is there', () async {
      final chunks = Stream.fromIterable(['Hello you. ', 'More']);
      readAlong.speakStream(chunks.asyncExpand((c) async* {
        yield c;
        if (c != 'More') {
          await Future<void>.delayed(const Duration(milliseconds: 30));
        }
      })).ignore();
      await Future<void>.delayed(const Duration(milliseconds: 10));
      await next();
      expect(host.texts, ['Hello you.']);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      await next();
      expect(host.texts, ['Hello you.', 'More']);
    });
  });

  group('previousSentence', () {
    test('starts this sentence again, then goes to the one before', () async {
      await read(text);
      await next();
      readAlong.onWordRange(host.id, 11, 14);
      await previous();
      expect(host.texts.last, 'The second one.');
      readAlong.onWordRange(host.id, 4, 10);
      await previous();
      expect(host.texts.last, 'The first one.');
      await previous();
      expect(host.texts.last, 'The first one.');
    });

    test('goes to the start of a sentence with two languages', () async {
      await read('We say مرحبا to all. The next one.');
      readAlong.onDone(host.id);
      await pumpEventQueue();
      expect(host.texts.last, 'مرحبا');
      await previous();
      expect(host.texts.last, 'We say');
    });
  });

  test('stays paused, and resume starts at the new place', () async {
    await read(text);
    readAlong.onWordRange(host.id, 4, 9);
    await readAlong.pause();
    final started = expectLater(readAlong.partStarts, emits(2));
    await next();
    await started;
    expect(readAlong.currentPart, 2);
    expect(readAlong.currentWord, isNull);
    expect(host.texts, hasLength(1));
    readAlong.resume().ignore();
    await pumpEventQueue();
    expect(host.texts.last, 'The second one.');
  });

  test('do nothing when nothing is read', () async {
    await next();
    await previous();
    await read(text);
    await readAlong.stop();
    await next();
    await previous();
    expect(host.texts, hasLength(1));
    expect(readAlong.state.value, ReadAlongState.idle);
  });

  group('in the background', () {
    Future<void> goTo(AppLifecycleState state) async {
      binding.handleAppLifecycleStateChanged(state);
      await pumpEventQueue();
    }

    // The app must be back for the next test.
    tearDown(() => goTo(AppLifecycleState.resumed));

    test('the voice reads on by default', () async {
      await read(text);
      await goTo(AppLifecycleState.paused);
      expect(readAlong.state.value, ReadAlongState.speaking);
    });

    test('it can pause, also during a phone call', () async {
      readAlong.whenInBackground = ReadAlongBackground.pause;
      await read(text);
      await goTo(AppLifecycleState.inactive); // still on the screen
      expect(readAlong.state.value, ReadAlongState.speaking);
      readAlong.onAudioLost();
      await goTo(AppLifecycleState.paused);
      readAlong.onAudioBack();
      await goTo(AppLifecycleState.resumed);
      expect(readAlong.state.value, ReadAlongState.paused);
      expect(host.texts, hasLength(1));
    });

    test('it can stop', () async {
      readAlong.whenInBackground = ReadAlongBackground.stop;
      await read(text);
      await goTo(AppLifecycleState.paused);
      expect(readAlong.state.value, ReadAlongState.idle);
    });

    test('nothing happens after dispose', () async {
      final other = AiReadAlong(host: host)
        ..whenInBackground = ReadAlongBackground.stop;
      await other.dispose();
      final stops = host.stops;
      await goTo(AppLifecycleState.paused);
      expect(host.stops, stops);
    });
  });
}
