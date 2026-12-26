// Finds out how long the screen freezes when the voice starts.
//
// Run it in the example folder, on a phone or a simulator:
//   flutter test integration_test/freeze_test.dart -d <device id>

import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('shows how long the screen freezes', (tester) async {
    final readAlong = AiReadAlong();
    final clock = Stopwatch()..start();

    // This timer should tick about every 10 ms. A long time without a tick means
    // that the app could not draw anything.
    var last = 0;
    var longest = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
      final now = clock.elapsedMilliseconds;
      if (now - last > longest) longest = now - last;
      last = now;
    });

    Future<int> measure(String name, Future<void> Function() job) async {
      last = clock.elapsedMilliseconds;
      longest = 0;
      final start = last;
      await job();
      await Future<void>.delayed(const Duration(milliseconds: 300));
      final time = clock.elapsedMilliseconds - start - 300;
      debugPrint('FREEZE $name: $longest ms (all together $time ms)');
      return longest;
    }

    // Speaks, and also shows when the first word came.
    Future<void> speak() async {
      final start = clock.elapsedMilliseconds;
      final sub = readAlong.wordRanges.take(1).listen((_) {
        debugPrint('  first word: ${clock.elapsedMilliseconds - start} ms');
      });
      await readAlong.speak('Hello, this is a test.');
      await sub.cancel();
    }

    await measure('doing nothing', () async {
      await Future<void>.delayed(const Duration(seconds: 1));
    });
    await measure('find the voice', () => readAlong.voiceStatus('en-US'));
    readAlong.audioMode = ReadAlongAudioMode.manual;
    await measure('1. text, without the sound settings', speak);
    readAlong.audioMode = ReadAlongAudioMode.pauseOthers;
    await measure('2. text, with the sound settings', speak);
    await measure('3. text', speak);

    timer.cancel();
    await readAlong.dispose();
  });
}
