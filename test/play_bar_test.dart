import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  late FakeHost host;
  late AiReadAlong readAlong;
  late ReadAlongTextController controller;
  final errors = <SpeechException>[];

  // 40 lines are longer than the screen.
  final text = [for (var i = 1; i <= 40; i++) 'This is line $i.'].join('\n\n');

  setUp(() {
    host = FakeHost();
    readAlong = AiReadAlong(host: host);
    controller = ReadAlongTextController();
    errors.clear();
  });
  tearDown(() async {
    await readAlong.dispose();
    controller.dispose();
  });

  Future<void> show(
    WidgetTester tester, {
    TextDirection direction = TextDirection.ltr,
    List<double> speeds = const [0.75, 1, 1.25, 1.5, 2],
    double width = 400,
    TextScaler scaler = TextScaler.noScaling,
  }) =>
      tester.pumpWidget(
        // No Material here: the bar must work without it.
        MediaQuery(
          data: MediaQueryData(textScaler: scaler),
          child: Directionality(
            textDirection: direction,
            child: Center(
              child: SizedBox(
                width: width,
                child: Column(
                  children: [
                    Expanded(
                      child: SingleChildScrollView(
                        child: ReadAlongText(
                          readAlong: readAlong,
                          controller: controller,
                          markdown: text,
                          style: const TextStyle(fontSize: 20),
                        ),
                      ),
                    ),
                    ReadAlongPlayBar(
                      readAlong: readAlong,
                      textController: controller,
                      speeds: speeds,
                      onPlay: () => readAlong.speakMarkdown(text).ignore(),
                      onError: errors.add,
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

  Finder button(String label) => find.bySemanticsLabel(label);

  Future<void> tap(WidgetTester tester, String label) async {
    await tester.tap(button(label));
    await tester.pump();
    await tester.pump();
  }

  // The silence between two sentences is a timer, so end the reading.
  Future<void> stop(WidgetTester tester) async {
    await readAlong.stop();
    await tester.pump(const Duration(seconds: 1));
  }

  testWidgets('plays, pauses and goes on', (tester) async {
    await show(tester);
    expect(button('Pause'), findsNothing);
    await tap(tester, 'Play');
    expect(host.texts, ['This is line 1.']);
    expect(button('Play'), findsNothing);
    readAlong.onWordRange(host.id, 5, 7);
    await tap(tester, 'Pause');
    expect(readAlong.isPaused, isTrue);
    await tap(tester, 'Play');
    expect(host.texts.last, 'is line 1.'); // resume, not a new start
    await stop(tester);
    expect(button('Play'), findsOneWidget);
  });

  testWidgets('follows a phone call', (tester) async {
    await show(tester);
    await tap(tester, 'Play');
    readAlong.onAudioLost();
    await tester.pump();
    expect(button('Play'), findsOneWidget);
    readAlong.onAudioBack();
    await tester.pump();
    expect(button('Pause'), findsOneWidget);
    await stop(tester);
  });

  testWidgets('moves by sentence, but only during a reading', (tester) async {
    await show(tester);
    await tap(tester, 'Next sentence');
    expect(host.texts, isEmpty);
    await tap(tester, 'Play');
    await tap(tester, 'Next sentence');
    await tap(tester, 'Next sentence');
    await tap(tester, 'Previous sentence');
    expect(host.texts, [
      'This is line 1.',
      'This is line 2.',
      'This is line 3.',
      'This is line 2.',
    ]);
    await stop(tester);
  });

  testWidgets('changes the speed and starts again after the last', (t) async {
    await show(t, speeds: [2, 1, 1.25]);
    expect(find.text('1x'), findsOneWidget);
    await tap(t, 'Speed 1');
    expect(readAlong.speed, 1.25);
    expect(find.text('1.25x'), findsOneWidget);
    await tap(t, 'Speed 1.25');
    await tap(t, 'Speed 2');
    expect(readAlong.speed, 1);

    await show(t, speeds: []);
    expect(find.text('1x'), findsNothing);
  });

  testWidgets('gives an error to onError', (tester) async {
    await show(tester);
    await tap(tester, 'Play');
    await tap(tester, 'Pause');
    host.failWith = 'engine-unavailable';
    await tap(tester, 'Play');
    expect(errors.single.error, SpeechError.engineUnavailable);
  });

  testWidgets('the back button appears after scrolling away', (tester) async {
    await show(tester);
    final place =
        tester.state<ScrollableState>(find.byType(Scrollable)).position;
    final scroll = find.byType(SingleChildScrollView);
    const back = 'Back to the current word';

    // Nothing is read, so there is no word to go back to.
    await tester.drag(scroll, const Offset(0, -900));
    await tester.pump();
    expect(button(back), findsNothing);
    place.jumpTo(0);

    await tap(tester, 'Play');
    await tap(tester, 'Next sentence');
    await tap(tester, 'Next sentence');
    readAlong.onWordRange(host.id, 0, 4);
    await tester.pump();
    // A short way: the word is still on the screen.
    await tester.drag(scroll, const Offset(0, -30));
    await tester.pump();
    expect(button(back), findsNothing);
    await tester.drag(scroll, const Offset(0, -900));
    await tester.pump();
    expect(button(back), findsOneWidget);

    // It also works while the reading is paused.
    await tap(tester, 'Pause');
    await tap(tester, back);
    await tester.pumpAndSettle();
    expect(place.pixels, 0);
    expect(button(back), findsNothing);

    // Scrolling back with the finger works too.
    await tester.drag(scroll, const Offset(0, -900));
    await tester.pump();
    expect(button(back), findsOneWidget);
    await tester.drag(scroll, const Offset(0, 950));
    await tester.pump();
    expect(button(back), findsNothing);

    await tester.drag(scroll, const Offset(0, -900));
    await stop(tester);
    expect(button(back), findsNothing);
  });

  testWidgets('screen readers get buttons with names', (tester) async {
    final handle = tester.ensureSemantics();
    await show(tester);
    expect(
      tester.getSemantics(button('Next sentence')),
      matchesSemantics(
        label: 'Next sentence',
        isButton: true,
        hasEnabledState: true,
      ),
    );
    tester.semantics.performAction(
      find.semantics.byLabel('Play'),
      SemanticsAction.tap,
    );
    await tester.pump();
    await tester.pump();
    expect(host.texts, ['This is line 1.']);
    await stop(tester);
    handle.dispose();
  });

  testWidgets('has room on a small phone with big text', (tester) async {
    await show(tester, width: 280, scaler: const TextScaler.linear(3));
    await tap(tester, 'Speed 1');
    expect(tester.takeException(), isNull);
  });

  testWidgets('is not mirrored in Arabic', (tester) async {
    await show(tester, direction: TextDirection.rtl);
    expect(
      tester.getCenter(button('Previous sentence')).dx,
      lessThan(tester.getCenter(button('Next sentence')).dx),
    );
  });
}
