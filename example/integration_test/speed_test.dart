// Speaks one text with different speeds and measures the time.
//
// Run it in the example folder, on a phone or a simulator:
//   flutter test integration_test/speed_test.dart -d <device id>

import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

const _text =
    'This is a short text to measure how fast the voice of this phone speaks. '
    'We read the same words again and again, and only the speed is different.';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('a higher speed needs less time', (tester) async {
    final readAlong = AiReadAlong();

    Future<int> measure(double speed) async {
      readAlong.speed = speed;
      final watch = Stopwatch()..start();
      await readAlong.speak(_text);
      return watch.elapsedMilliseconds;
    }

    await measure(1); // the first times are slower, because the voice loads
    await measure(1);
    final times = <double, int>{};
    for (final speed in [0.5, 0.75, 1.0, 1.25, 1.5, 1.75, 2.0]) {
      times[speed] = await measure(speed);
    }
    times.forEach((speed, time) {
      final real = (times[1.0]! / time).toStringAsFixed(2);
      debugPrint('SPEED $speed: $time ms, really ${real}x');
    });
    expect(times[0.5], greaterThan(times[1.0]!));
    expect(times[2.0], lessThan(times[1.0]!));
    await readAlong.dispose();
  });
}
