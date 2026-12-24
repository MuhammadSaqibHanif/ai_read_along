import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

// A phone that has no voice for some languages.
class _HostWithout extends FakeHost {
  _HostWithout(this.missing, {this.code = 'voice-not-installed'});

  final Set<String> missing;
  final String code;
  final asked = <String>[];

  @override
  Future<void> speak(SpeakRequest request) async {
    asked.add(request.languageTag);
    if (missing.contains(request.languageTag)) {
      throw PlatformException(code: code);
    }
    return super.speak(request);
  }
}

// "script:text" of all the words.
List<String> cut(String text) => [
      for (final part in const Segmenter().segment(text))
        if (part is Words) '${part.script.name}:${part.text}',
    ];

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('finds the script and its voice', () {
    for (final (text, script, tag) in [
      ('Bonjour à tous', Script.latin, 'en-US'),
      ('Tiếng Việt', Script.latin, 'en-US'),
      ('یہ اردو ہے', Script.arabic, 'ar-SA'),
      ('Привет, как дела?', Script.cyrillic, 'ru-RU'),
      ('Η Αθήνα είναι ωραία', Script.greek, 'el-GR'),
      ('שלום עולם', Script.hebrew, 'he-IL'),
      ('नमस्ते दुनिया', Script.devanagari, 'hi-IN'),
      ('আমি বাংলা বলি', Script.bengali, 'bn-IN'),
      ('ਸਤ ਸ੍ਰੀ ਅਕਾਲ', Script.gurmukhi, 'pa-IN'),
      ('કેમ છો', Script.gujarati, 'gu-IN'),
      ('வணக்கம் உலகம்', Script.tamil, 'ta-IN'),
      ('నమస్కారం', Script.telugu, 'te-IN'),
      ('ನಮಸ್ಕಾರ', Script.kannada, 'kn-IN'),
      ('നമസ്കാരം', Script.malayalam, 'ml-IN'),
      ('สวัสดีครับ', Script.thai, 'th-TH'),
      ('你好，世界', Script.chinese, 'zh-CN'),
      ('こんにちは世界', Script.japanese, 'ja-JP'),
      ('안녕하세요 여러분', Script.korean, 'ko-KR'),
    ]) {
      test(script.name, () {
        expect(cut(text), ['${script.name}:$text']);
        expect(const VoiceMap().tagFor(script), tag);
      });
    }
  });

  test('every script can get another voice', () {
    const map = VoiceMap(bengali: 'bn-BD', chinese: 'zh-TW');
    expect(map.tagFor(Script.bengali), 'bn-BD');
    expect(map.tagFor(Script.chinese), 'zh-TW');
  });

  test('mixed languages get their own parts', () {
    expect(cut('Say नमस्ते or Привет now.'), [
      'latin:Say',
      'devanagari:नमस्ते',
      'latin:or',
      'cyrillic:Привет',
      'latin:now.',
    ]);
  });

  test('the mark । does not change the voice', () {
    expect(cut('আমি ভালো আছি। তুমি?'), [
      'bengali:আমি ভালো আছি।',
      'bengali:তুমি?',
    ]);
  });

  test('signs keep the voice of the sentence', () {
    expect(cut('The area is πr² and Δx is 5 µm.'), hasLength(1));
    expect(cut('It costs ฿100.'), hasLength(1));
    expect(cut('عندي ٥ × ٣ كتب'), hasLength(1));
  });

  group('Japanese and Chinese', () {
    test('a short Japanese title without kana is Japanese', () {
      expect(cut('東京都\n\nここは日本の首都です。'), [
        'japanese:東京都',
        'japanese:ここは日本の首都です。',
      ]);
    });

    test('a Japanese word in a Chinese text', () {
      expect(cut('在日本，人们见面的时候常常会说「はい」，这是一个非常常见的词语。'), [
        'chinese:在日本，人们见面的时候常常会说「',
        'japanese:はい」，',
        'chinese:这是一个非常常见的词语。',
      ]);
    });

    test('a stream remembers that the answer is Japanese', () async {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final chunks = StreamController<String>();
      unawaited(readAlong.speakStream(chunks.stream));
      chunks.add('ここは日本です。東京。次');
      await pumpEventQueue();
      expect(
        readAlong.parts.whereType<Words>().map((w) => w.script),
        [Script.japanese, Script.japanese],
      );
      await readAlong.stop();
      unawaited(chunks.close());
    });
  });

  group('a missing voice', () {
    const text = 'One สวัสดี two สวัสดี three.';
    const skipMissing = VoiceMap(skipMissingVoices: true);

    // Ends every text until there is nothing more to speak.
    Future<void> finishAll(
        WidgetTester tester, AiReadAlong readAlong, FakeHost host) async {
      for (var i = 0; i < 10; i++) {
        if (host.spoken.isNotEmpty) readAlong.onDone(host.id);
        await tester.pump(TextSplitter.paragraphPause);
      }
    }

    testWidgets('stops the reading by default', (tester) async {
      final host = _HostWithout({'th-TH'});
      final readAlong = AiReadAlong(host: host);
      Object? error;
      unawaited(
        readAlong.speakMarkdown(text).catchError((Object e) => error = e),
      );
      await finishAll(tester, readAlong, host);
      expect(host.texts, ['One']);
      expect(error, isA<SpeechException>());
    });

    testWidgets('goes on with skipMissingVoices, and asks once',
        (tester) async {
      final host = _HostWithout({'th-TH'});
      final readAlong = AiReadAlong(host: host);
      var ended = false;
      unawaited(
        readAlong
            .speakMarkdown(text, voiceMap: skipMissing)
            .then((_) => ended = true),
      );
      await finishAll(tester, readAlong, host);
      expect(host.texts, ['One', 'two', 'three.']);
      expect(host.asked, ['en-US', 'th-TH', 'en-US', 'en-US']);
      expect(ended, isTrue);
    });

    testWidgets('does not leave two pauses', (tester) async {
      final host = _HostWithout({'th-TH'});
      final readAlong = AiReadAlong(host: host);
      unawaited(
        readAlong.speakMarkdown(
          'One.\n\nสวัสดี\n\nTwo.',
          voiceMap: skipMissing,
        ),
      );
      await tester.pump();
      readAlong.onDone(host.id);
      await tester.pump(TextSplitter.paragraphPause);
      await tester.pump();
      expect(host.texts, ['One.', 'Two.']);
      unawaited(readAlong.stop());
    });

    testWidgets('still throws if nothing could be read', (tester) async {
      final host = _HostWithout({'th-TH'});
      final readAlong = AiReadAlong(host: host);
      Object? error;
      var dones = 0;
      final sub = readAlong.done.listen((_) => dones++);
      unawaited(
        readAlong
            .speakMarkdown('สวัสดี\n\nสวัสดี', voiceMap: skipMissing)
            .catchError((Object e) => error = e),
      );
      await finishAll(tester, readAlong, host);
      expect((error as SpeechException?)?.languageTag, 'th-TH');
      expect(dones, 1);
      unawaited(sub.cancel());
    });

    testWidgets('a broken engine always stops the reading', (tester) async {
      final host = _HostWithout({'en-US'}, code: 'engine-unavailable');
      final readAlong = AiReadAlong(host: host);
      Object? error;
      unawaited(
        readAlong
            .speakMarkdown(text, voiceMap: skipMissing)
            .catchError((Object e) => error = e),
      );
      await tester.pump();
      expect(
        (error as SpeechException?)?.error,
        SpeechError.engineUnavailable,
      );
    });
  });

  testWidgets('Hebrew is drawn from right to left', (tester) async {
    final readAlong = AiReadAlong(host: FakeHost());
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: ReadAlongText(
          readAlong: readAlong,
          parts: AiReadAlong.partsOf('שלום עולם'),
        ),
      ),
    );
    final text = tester.widget<RichText>(find.byType(RichText).first);
    expect(text.textDirection, TextDirection.rtl);
  });
}
