// Finds out if the chat page freezes while an answer arrives.
//
// Run it in the example folder, on a phone or a simulator:
//   flutter test integration_test/chat_freeze_test.dart -d <device id>

import 'dart:async';
import 'dart:ui';

import 'package:ai_read_along_example/chat/chat_bloc.dart';
import 'package:ai_read_along_example/chat/chat_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  // Draw all the time, like the real app.
  binding.framePolicy = LiveTestWidgetsFlutterBindingFramePolicy.fullyLive;

  testWidgets('shows when the chat freezes', (tester) async {
    final clock = Stopwatch()..start();
    String at() => '${clock.elapsedMilliseconds} ms';

    // Ticks every 10 ms. No tick = the Dart code or the main thread is busy.
    var last = 0;
    final timer = Timer.periodic(const Duration(milliseconds: 10), (_) {
      final now = clock.elapsedMilliseconds;
      if (now - last > 100) {
        debugPrint('CHAT no tick for ${now - last} ms, until $now ms');
      }
      last = now;
    });

    // What each slow frame needed.
    int? lastFrame;
    void onFrames(List<FrameTiming> frames) {
      for (final f in frames) {
        final end = f.timestampInMicroseconds(FramePhase.rasterFinish);
        final gap = lastFrame == null ? 0 : (end - lastFrame!) ~/ 1000;
        lastFrame = end;
        final build = f.buildDuration.inMilliseconds;
        final raster = f.rasterDuration.inMilliseconds;
        if (gap > 100 || build > 100 || raster > 100) {
          debugPrint(
            'CHAT slow frame: $gap ms after the last one, build $build ms, raster $raster ms (seen at ${at()})',
          );
        }
      }
    }

    binding.addTimingsCallback(onFrames);

    await tester.pumpWidget(const MaterialApp(home: ChatPage()));
    await tester.pump(const Duration(seconds: 1));
    final bloc = BlocProvider.of<ChatBloc>(
      tester.element(find.byType(ChatView)),
    );
    bloc.readAlong.state.addListener(
      () => debugPrint(
        'CHAT voice: ${bloc.readAlong.state.value.name} (${at()})',
      ),
    );

    for (final question in [
      'What is Flutter?',
      'Give me 3 tips to learn faster',
    ]) {
      debugPrint('CHAT ---- $question (${at()})');
      final sub = bloc.readAlong.partRanges
          .take(1)
          .listen((_) => debugPrint('CHAT first word (${at()})'));
      bloc.add(ChatQuestionSent(question));
      await tester.pump(const Duration(seconds: 7));
      await sub.cancel();
    }

    binding.removeTimingsCallback(onFrames);
    timer.cancel();
    await tester.pumpWidget(const SizedBox()); // closes the page and the voice
  });
}
