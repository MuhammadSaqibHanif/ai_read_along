import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('a missing voice throws and sends done once', () async {
    final readAlong = AiReadAlong(
      host: FakeHost(failWith: 'voice-not-installed'),
    );
    var done = 0;
    readAlong.done.listen((_) => done++);
    await expectLater(
      readAlong.speak('x', languageTag: 'ur-PK'),
      throwsA(isA<SpeechException>()),
    );
    await pumpEventQueue();
    expect(done, 1);
  });

  test('an error while speaking throws', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    final playing = expectLater(
      readAlong.speak('x'),
      throwsA(isA<SpeechException>()),
    );
    await pumpEventQueue();
    readAlong.onError(host.id, 'synthesis-failed', 'boom');
    await playing;
  });

  test('a voice error ends an open stream at once', () async {
    final readAlong = AiReadAlong(
      host: FakeHost(failWith: 'voice-not-installed'),
    );
    final chunks = StreamController<String>();
    final playing = expectLater(
      readAlong.speakStream(chunks.stream),
      throwsA(isA<SpeechException>()),
    );
    chunks.add('Hello there. ');
    await playing; // the stream is still open
    await chunks.close();
  });

  test('late events of the old text are ignored', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    final ranges = <WordRange>[];
    readAlong.wordRanges.listen(ranges.add);
    unawaited(readAlong.speak('old text'));
    await pumpEventQueue();
    final oldId = host.id;
    var finished = false;
    unawaited(readAlong.speak('new text').then((_) => finished = true));
    await pumpEventQueue();
    readAlong.onWordRange(oldId, 4, 8);
    readAlong.onDone(oldId);
    await pumpEventQueue();
    expect(ranges, isEmpty);
    expect(finished, isFalse);
    readAlong.onDone(host.id);
    await pumpEventQueue();
    expect(finished, isTrue);
  });

  test('done fires once, after the last part', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    var done = 0;
    readAlong.done.listen((_) => done++);
    final playing = readAlong.speakParts(const [Words('One.'), Words('Two.')]);
    await pumpEventQueue();
    readAlong.onDone(host.id);
    await pumpEventQueue();
    expect(done, 0);
    readAlong.onDone(host.id);
    await playing;
    await pumpEventQueue();
    expect(done, 1);
  });

  test('pause and resume work after speak()', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    unawaited(readAlong.speak('Hello big world'));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 6, 9);
    await readAlong.pause();
    expect(readAlong.isPaused, isTrue);
    unawaited(readAlong.resume());
    await pumpEventQueue();
    expect(host.spoken.last.text, 'big world');
  });

  test('long text is cut, positions stay in the full text', () async {
    final host = FakeHost(max: 10);
    final readAlong = AiReadAlong(host: host);
    final ranges = <WordRange>[];
    readAlong.wordRanges.listen(ranges.add);
    const text = 'Hello big wide world';
    final playing = readAlong.speak(text);
    await pumpEventQueue();
    final said = <String>[];
    while (said.join().length < text.length) {
      final t = host.spoken.last.text;
      said.add(t);
      if (t.contains('world')) {
        readAlong.onWordRange(
          host.id,
          t.indexOf('world'),
          t.indexOf('world') + 5,
        );
      }
      readAlong.onDone(host.id);
      await pumpEventQueue();
    }
    await playing;
    expect(said.every((t) => t.length <= 10), isTrue);
    expect(said.join(), text);
    expect(text.substring(ranges.single.start, ranges.single.end), 'world');
  });

  test('a second object takes the voice, the first is told', () async {
    final a = FakeHost(), b = FakeHost();
    final first = AiReadAlong(host: a), second = AiReadAlong(host: b);
    var firstDone = 0;
    first.done.listen((_) => firstDone++);
    final playing = first.speak('one');
    await pumpEventQueue();
    unawaited(second.speak('two'));
    await playing;
    await pumpEventQueue();
    expect(firstDone, 1);
    expect(a.stops, 1);
    await first.stop(); // must not stop the voice of the second object
    await first.dispose();
    expect(a.stops, 1);
    expect(b.stops, 0);
    await second.dispose();
    expect(b.stops, 1);
    expect(() => second.speak('x'), throwsStateError);
  });

  test('pause right after stop does nothing', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    unawaited(
      readAlong.speakParts(const [
        Words('One.'),
        Pause(Duration(milliseconds: 100)),
        Words('Two.'),
      ]),
    );
    await pumpEventQueue();
    readAlong.onDone(host.id); // now in the silence
    await pumpEventQueue();
    await readAlong.stop();
    await readAlong.pause();
    expect(readAlong.isPaused, isFalse);
  });

  test('a language tag on Words wins over VoiceMap', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    unawaited(
      readAlong.speakParts(const [Words('سلام', Script.arabic, 'ur-PK')]),
    );
    await pumpEventQueue();
    expect(host.spoken.last.languageTag, 'ur-PK');
  });

  test('the exception says which error and which language', () async {
    final readAlong = AiReadAlong(
      host: FakeHost(failWith: 'voice-not-installed'),
    );
    await expectLater(
      readAlong.speak('سلام', languageTag: 'ur-PK'),
      throwsA(
        isA<SpeechException>()
            .having((e) => e.error, 'error', SpeechError.voiceNotInstalled)
            .having((e) => e.languageTag, 'languageTag', 'ur-PK'),
      ),
    );
  });

  test('isLanguageAvailable asks the phone', () async {
    final readAlong = AiReadAlong(host: FakeHost());
    expect(await readAlong.isLanguageAvailable('en-US'), isTrue);
    expect(await readAlong.isLanguageAvailable('ur-PK'), isFalse);

    final broken = AiReadAlong(host: FakeHost(failWith: 'engine-unavailable'));
    await expectLater(
      broken.isLanguageAvailable('en-US'),
      throwsA(
        isA<SpeechException>().having(
          (e) => e.error,
          'error',
          SpeechError.engineUnavailable,
        ),
      ),
    );
  });

  test('stop when nothing is reading does not send done', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    var done = 0;
    readAlong.done.listen((_) => done++);
    await readAlong.stop();
    await pumpEventQueue();
    expect(done, 0);

    unawaited(readAlong.speak('Hi'));
    await pumpEventQueue();
    await readAlong.stop();
    await readAlong.stop();
    await pumpEventQueue();
    expect(done, 1);
  });

  test('stop ends at once, also when the AI stream hangs', () async {
    // This stream never sends anything and can never be closed.
    Stream<String> hangs() async* {
      await Completer<void>().future;
    }

    final readAlong = AiReadAlong(host: FakeHost());
    final playing = readAlong.speakStream(hangs());
    await pumpEventQueue();
    await readAlong.stop();
    await playing.timeout(const Duration(seconds: 2));
  });
}
