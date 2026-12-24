import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late FakeHost host;
  late AiReadAlong readAlong;

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
  });

  List<double> speeds() => [for (final r in host.spoken) r.speed];

  test('is normal by default, and the next text uses a new speed', () async {
    unawaited(readAlong.speak('One.'));
    await pumpEventQueue();
    await readAlong.stop();
    readAlong.speed = 1.5;
    unawaited(readAlong.speak('Two.'));
    await pumpEventQueue();
    expect(speeds(), [1.0, 1.5]);
    await readAlong.stop();
  });

  test('a change starts the current word again', () async {
    var ended = false;
    var dones = 0;
    final sub = readAlong.done.listen((_) => dones++);
    final reading = readAlong.speak('One two three.');
    unawaited(reading.then((_) => ended = true));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 4, 7);

    readAlong.speed = 2;
    await pumpEventQueue();
    expect(host.texts, ['One two three.', 'two three.']);
    expect(speeds(), [1.0, 2.0]);
    expect(ended, isFalse); // it is still the same reading
    expect(dones, 0);

    // The word places are still places in the full text.
    readAlong.onWordRange(host.id, 4, 9);
    expect(readAlong.currentWord, (part: 0, start: 8, end: 13));

    readAlong.onDone(host.id);
    await reading;
    await pumpEventQueue();
    expect(dones, 1);
    await sub.cancel();
  });

  test('works in a long text that is cut into pieces', () async {
    host = FakeHost(max: 8);
    readAlong = AiReadAlong(host: host);
    final reading = readAlong.speak('One two three four.');
    await pumpEventQueue();
    readAlong.onDone(host.id);
    await pumpEventQueue();
    expect(host.texts, ['One two ', 'three ']);
    readAlong.speed = 0.5;
    await pumpEventQueue();
    readAlong.onDone(host.id);
    await pumpEventQueue();
    readAlong.onDone(host.id);
    await reading;
    expect(host.texts, ['One two ', 'three ', 'three ', 'four.']);
  });

  test('the same speed does not start the word again', () async {
    unawaited(readAlong.speak('One.'));
    await pumpEventQueue();
    readAlong.speed = 1;
    await pumpEventQueue();
    expect(host.texts, ['One.']);
    await readAlong.stop();
  });

  test('a change during pause does not start the voice', () async {
    unawaited(readAlong.speak('One two.'));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 4, 7);
    await readAlong.pause();
    readAlong.speed = 1.5;
    await pumpEventQueue();
    expect(host.texts, ['One two.']);
    unawaited(readAlong.resume());
    await pumpEventQueue();
    expect(host.texts.last, 'two.');
    expect(speeds().last, 1.5);
    await readAlong.stop();
  });

  test('stop and a new text win right after a change', () async {
    final first = readAlong.speak('One two.');
    await pumpEventQueue();
    readAlong
      ..onWordRange(host.id, 4, 7)
      ..speed = 1.5;
    final second = readAlong.speak('A.');
    await first;
    await pumpEventQueue();
    expect(host.texts, ['One two.', 'A.']);

    readAlong.speed = 2;
    await readAlong.stop();
    await second;
    await pumpEventQueue();
    expect(host.texts, ['One two.', 'A.']);
  });

  test('does not accept a speed that is too low or too high', () {
    for (final speed in [0.0, 0.4, 2.1, -1.0, double.nan]) {
      expect(() => readAlong.speed = speed, throwsArgumentError);
    }
    expect(readAlong.speed, 1);
  });

  test('pitch and volume work like speed', () async {
    unawaited(readAlong.speak('One two.'));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 4, 7);
    readAlong.pitch = 1.5;
    await pumpEventQueue();
    readAlong.volume = 0.25;
    await pumpEventQueue();
    expect(host.texts, ['One two.', 'two.', 'two.']);
    expect(
      [for (final r in host.spoken) (r.pitch, r.volume)],
      [(1.0, 1.0), (1.5, 1.0), (1.5, 0.25)],
    );
    await readAlong.stop();
  });

  test('pitch and volume accept only good numbers', () {
    for (final bad in [0.4, 2.1, double.nan]) {
      expect(() => readAlong.pitch = bad, throwsArgumentError);
    }
    for (final bad in [-0.1, 1.1, double.nan]) {
      expect(() => readAlong.volume = bad, throwsArgumentError);
    }
  });
}
