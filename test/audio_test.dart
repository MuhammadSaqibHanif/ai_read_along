import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHost host;
  late AiReadAlong readAlong;
  late List<ReadAlongState> states;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
    states = [];
    readAlong.state.addListener(() => states.add(readAlong.state.value));
  });

  group('state', () {
    test('follows a reading from start to end', () async {
      expect(readAlong.state.value, ReadAlongState.idle);
      final reading = readAlong.speak('Hello world');
      await pumpEventQueue();
      readAlong.onDone(host.id);
      await reading;
      expect(states, [
        ReadAlongState.preparing,
        ReadAlongState.speaking,
        ReadAlongState.completed,
      ]);
    });

    test('shows pause, resume and stop', () async {
      readAlong.speak('Hello world').ignore();
      await pumpEventQueue();
      await readAlong.pause();
      expect(readAlong.state.value, ReadAlongState.paused);
      expect(readAlong.state.value.isReading, isFalse);
      readAlong.resume().ignore();
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.speaking);
      expect(readAlong.state.value.isReading, isTrue);
      await readAlong.stop();
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.idle);
    });

    test('shows an error, and a new reading clears it', () async {
      host.failWith = 'language-not-supported';
      await expectLater(
        readAlong.speak('سلام', languageTag: 'ur-PK'),
        throwsA(isA<SpeechException>()),
      );
      expect(readAlong.state.value, ReadAlongState.failed);
      expect(readAlong.error?.error, SpeechError.languageNotSupported);
      host.failWith = null;
      readAlong.speak('Hello').ignore();
      expect(readAlong.error, isNull);
      expect(readAlong.state.value, ReadAlongState.preparing);
    });

    test('is preparing while a stream has no new sentence', () async {
      final chunks = Stream.fromFuture(
        Future.delayed(const Duration(milliseconds: 20), () => 'Hello.'),
      );
      final reading = readAlong.speakStream(chunks);
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.preparing);
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(readAlong.state.value, ReadAlongState.speaking);
      readAlong.onDone(host.id);
      await reading;
      expect(readAlong.state.value, ReadAlongState.completed);
    });

    test('tells nobody when the screen closes', () async {
      readAlong.speak('Hello').ignore();
      await pumpEventQueue();
      states.clear();
      await readAlong.dispose();
      await pumpEventQueue();
      expect(states, isEmpty);
    });
  });

  group('a phone call', () {
    Future<void> readTwoWords() async {
      readAlong.speak('Hello world').ignore();
      await pumpEventQueue();
      readAlong.onWordRange(host.id, 6, 11);
    }

    test('pauses, and the voice goes on from the same word', () async {
      await readTwoWords();
      readAlong.onAudioLost();
      await pumpEventQueue();
      expect(readAlong.isPaused, isTrue);
      expect(host.stops, 1);
      expect(host.releases, 0); // or the phone could not tell us it is over
      readAlong.onAudioBack();
      await pumpEventQueue();
      expect(host.texts, ['Hello world', 'world']);
      expect(readAlong.state.value, ReadAlongState.speaking);
    });

    test('stays paused if the app wants that', () async {
      readAlong.resumeAfterInterruption = false;
      await readTwoWords();
      readAlong.onAudioLost();
      readAlong.onAudioBack();
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.paused);
      expect(host.texts, ['Hello world']);
    });

    test('does not start a voice that the user paused', () async {
      await readTwoWords();
      await readAlong.pause();
      readAlong.onAudioLost();
      readAlong.onAudioBack();
      await pumpEventQueue();
      expect(host.texts, ['Hello world']);
    });

    test('a pause or stop during the call counts', () async {
      for (final action in [readAlong.pause, readAlong.stop]) {
        host.spoken.clear();
        await readTwoWords();
        readAlong.onAudioLost();
        await action();
        readAlong.onAudioBack();
        await pumpEventQueue();
        expect(host.texts, ['Hello world']);
      }
    });

    test('an old error of the stopped voice is ignored', () async {
      await readTwoWords();
      final id = host.id;
      readAlong.onAudioLost();
      readAlong.onError(id, 'synthesis-failed', 'iOS stopped the voice');
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.paused);
    });

    test('keeps the word if we cannot start during a call', () async {
      await readTwoWords();
      await readAlong.pause();
      host.failWith = 'audio-busy';
      await expectLater(
        readAlong.resume(),
        throwsA(
          isA<SpeechException>()
              .having((e) => e.error, 'error', SpeechError.audioBusy)
              .having((e) => e.isVoiceMissing, 'isVoiceMissing', isFalse),
        ),
      );
      expect(readAlong.state.value, ReadAlongState.paused);
      host.failWith = null;
      readAlong.resume().ignore();
      await pumpEventQueue();
      expect(host.texts.last, 'world');
    });

    test('a failed start after the call does not crash the app', () async {
      await readTwoWords();
      readAlong.onAudioLost();
      host.failWith = 'engine-unavailable';
      readAlong.onAudioBack();
      await pumpEventQueue();
      expect(readAlong.state.value, ReadAlongState.failed);
      expect(readAlong.error?.error, SpeechError.engineUnavailable);
    });
  });

  group('the sound', () {
    test('is given back at the end and after stop, not in between', () async {
      final reading = readAlong.speakMarkdown('One. Two.');
      await pumpEventQueue();
      readAlong.onDone(host.id);
      await Future<void>.delayed(TextSplitter.sentencePause * 2);
      expect(host.releases, 0);
      readAlong.onDone(host.id);
      await reading;
      expect(host.releases, 1);

      readAlong.speak('Hello').ignore();
      await pumpEventQueue();
      await readAlong.pause();
      expect(host.releases, 1);
      await readAlong.stop();
      expect(host.releases, 2);
    });

    test('is given back after an error', () async {
      host.failWith = 'synthesis-failed';
      await expectLater(readAlong.speak('Hi'), throwsA(isA<SpeechException>()));
      expect(host.releases, 1);
    });

    test('the phone gets the mode of the app', () async {
      readAlong.speak('Hello').ignore();
      await pumpEventQueue();
      expect(host.spoken.last.audioMode, ReadAlongAudioMode.pauseOthers);
      readAlong.audioMode = ReadAlongAudioMode.manual;
      readAlong.speak('Hello').ignore();
      await pumpEventQueue();
      expect(host.spoken.last.audioMode, ReadAlongAudioMode.manual);
    });

    test('a problem with giving back does not break the reading', () async {
      final broken = _BrokenRelease();
      final reader = AiReadAlong(host: broken);
      final reading = reader.speak('Hello');
      await pumpEventQueue();
      reader.onDone(broken.id);
      await reading;
      await reader.stop();
    });
  });
}

class _BrokenRelease extends FakeHost {
  @override
  Future<void> releaseAudio() async => throw PlatformException(code: 'x');
}
