import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/text/language_name.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

class _Host extends FakeHost {
  bool canOpen = true;
  int opened = 0;

  @override
  Future<bool> openVoiceDownload() async {
    opened++;
    return canOpen;
  }
}

void main() {
  late _Host host;
  late AiReadAlong readAlong;
  bool? result;

  setUp(() {
    host = _Host()..status = VoiceStatus.needsDownload;
    readAlong = AiReadAlong(host: host);
    result = null;
  });

  // An app without Material, with one button that opens the dialog.
  Future<void> open(
    WidgetTester tester, {
    MissingVoiceTexts texts = const MissingVoiceTexts(),
    String? languageName,
    TextDirection direction = TextDirection.ltr,
  }) async {
    await tester.pumpWidget(
      WidgetsApp(
        color: const Color(0xFFFFFFFF),
        builder: (_, child) =>
            Directionality(textDirection: direction, child: child!),
        onGenerateRoute: (_) => PageRouteBuilder<void>(
          pageBuilder: (context, _, __) => GestureDetector(
            onTap: () async => result = await showMissingVoiceDialog(
              context,
              readAlong: readAlong,
              languageTag: 'ur-PK',
              languageName: languageName,
              texts: texts,
            ),
            child: const Text('open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('open'));
    await tester.pumpAndSettle();
  }

  testWidgets('a ready voice needs no dialog', (tester) async {
    host.status = VoiceStatus.ready;
    await open(tester);
    expect(result, isTrue);
    expect(find.text('Voice is missing'), findsNothing);
  });

  testWidgets('says which voice is missing, and can be closed', (tester) async {
    await open(tester);
    expect(find.text('Voice is missing'), findsOneWidget);
    expect(find.textContaining('the voice for Urdu.'), findsOneWidget);
    expect(find.textContaining('choose Urdu in the list'), findsOneWidget);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
    expect(result, isFalse);
    expect(find.text('open'), findsOneWidget); // the page is still there
  });

  testWidgets('a tap next to the dialog closes it', (tester) async {
    await open(tester);
    await tester.tapAt(const Offset(5, 5));
    await tester.pumpAndSettle();
    expect(result, isFalse);
  });

  testWidgets('closes by itself when the download ends', (tester) async {
    await open(tester);
    await tester.tap(find.text('Download'));
    await tester.pump(const Duration(seconds: 5));
    expect(host.opened, 1);
    expect(find.textContaining('closes when the voice is'), findsOneWidget);
    host.status = VoiceStatus.ready;
    await tester.pump(const Duration(seconds: 2));
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('asks again when the user comes back to the app', (tester) async {
    await open(tester);
    host.status = VoiceStatus.ready;
    tester.binding
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed)
      // Two times in a row must not close the page too.
      ..handleAppLifecycleStateChanged(AppLifecycleState.inactive)
      ..handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(result, isTrue);
    expect(find.text('open'), findsOneWidget);
  });

  testWidgets('tells the steps if the screen does not open', (tester) async {
    host.canOpen = false;
    await open(tester);
    await tester.tap(find.text('Download'));
    await tester.pump();
    await tester.pump();
    expect(find.textContaining('text-to-speech'), findsOneWidget);
    expect(find.text('Download'), findsNothing);
    await tester.tap(find.text('Not now'));
    await tester.pumpAndSettle();
  });

  testWidgets(
    'no voice for this language',
    (tester) async {
      host.status = VoiceStatus.notSupported;
      await open(tester);
      expect(find.text('Download'), findsNothing);
      expect(find.textContaining('has no voice for Urdu.'), findsOneWidget);
      expect(
        find.textContaining('Accessibility'),
        defaultTargetPlatform == TargetPlatform.iOS
            ? findsOneWidget
            : findsNothing,
      );
    },
    variant: const TargetPlatformVariant(
      {TargetPlatform.iOS, TargetPlatform.android},
    ),
  );

  testWidgets('own words, right to left, very large text', (tester) async {
    tester.platformDispatcher.textScaleFactorTestValue = 3;
    addTearDown(tester.platformDispatcher.clearAllTestValues);
    await open(
      tester,
      direction: TextDirection.rtl,
      languageName: 'اردو',
      texts: const MissingVoiceTexts(
        title: 'آواز موجود نہیں',
        needsDownload: '{language} کی آواز ڈاؤن لوڈ کریں۔',
        download: 'ڈاؤن لوڈ',
        close: 'ابھی نہیں',
      ),
    );
    expect(tester.takeException(), isNull);
    expect(find.text('اردو کی آواز ڈاؤن لوڈ کریں۔'), findsOneWidget);
    expect(find.text('ڈاؤن لوڈ'), findsOneWidget);
  });

  testWidgets('a missing speech engine is an exception', (tester) async {
    final broken = AiReadAlong(host: FakeHost(failWith: 'engine-unavailable'));
    await tester.pumpWidget(const SizedBox());
    await expectLater(
      showMissingVoiceDialog(
        tester.element(find.byType(SizedBox)),
        readAlong: broken,
        languageTag: 'ur-PK',
      ),
      throwsA(isA<SpeechException>()),
    );
  });

  testWidgets('does not take the typewriter font of the app', (tester) async {
    for (final font in [null, 'Nastaliq']) {
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          home: Builder(
            builder: (context) => GestureDetector(
              onTap: () => showMissingVoiceDialog(
                context,
                readAlong: readAlong,
                languageTag: 'ur-PK',
                textStyle: TextStyle(fontFamily: font),
              ),
              child: const Text('open'),
            ),
          ),
        ),
      );
      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      for (final text in ['Voice is missing', 'Not now', 'Download']) {
        final drawn = tester.widget<RichText>(
          find.descendant(
            of: find.text(text),
            matching: find.byType(RichText),
          ),
        );
        expect(drawn.text.style?.fontFamily, font);
      }
    }
  });

  test('knows the names of languages', () {
    expect(languageNameOf('as-IN'), 'Assamese');
    expect(languageNameOf('fil-PH'), 'Filipino');
    expect(languageNameOf('yue-HK'), 'Cantonese');
    expect(languageNameOf('EN-us'), 'English');
    expect(languageNameOf('xx-XX'), 'xx-XX');
  });

  test('isVoiceMissing', () {
    for (final error in SpeechError.values) {
      expect(
        SpeechException(error).isVoiceMissing,
        const {
          SpeechError.voiceNotInstalled,
          SpeechError.languageNotSupported,
          SpeechError.noInternet,
        }.contains(error),
      );
    }
    expect(
      SpeechException.fromPlatform(PlatformException(code: 'no-internet'))
          .isVoiceMissing,
      isTrue,
    );
  });
}
