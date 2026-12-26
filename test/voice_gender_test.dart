import 'dart:async';

import 'package:ai_read_along/ai_read_along.dart';
import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

const _male = VoiceGender.male;
const _female = VoiceGender.female;

VoiceData _voice(
  String id,
  String languageTag, {
  VoiceGender? gender = _male,
  int quality = 300,
  bool needsInternet = false,
  bool isInstalled = true,
}) =>
    VoiceData(
      id: id,
      name: id,
      languageTag: languageTag,
      quality: quality,
      needsInternet: needsInternet,
      isInstalled: isInstalled,
      gender: gender,
    );

class _Phone extends FakeHost {
  _Phone(this.list, {super.failWith});

  List<VoiceData> list;
  int asked = 0;

  @override
  Future<List<VoiceData>> voices() async {
    asked++;
    final code = failWith;
    if (code != null) throw PlatformException(code: code);
    return list;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // The voice that reads [text] on a phone with these voices.
  Future<String?> chosen(
    List<VoiceData> list, {
    String languageTag = 'ar-SA',
    VoiceGender? gender = _male,
  }) async {
    final host = _Phone(list);
    final readAlong = AiReadAlong(host: host)..voiceGender = gender;
    unawaited(readAlong.speak('Text', languageTag: languageTag));
    await pumpEventQueue();
    await readAlong.stop();
    return host.spoken.single.voiceId;
  }

  test('takes a voice of the wanted gender', () async {
    final list = [
      _voice('woman', 'ar-SA', gender: _female),
      _voice('unknown', 'ar-SA', gender: null),
      _voice('man', 'ar-SA'),
    ];
    expect(await chosen(list), 'man');
    expect(await chosen(list, gender: _female), 'woman');
    expect(await chosen(list, gender: null), isNull); // the phone chooses
  });

  test('without such a voice, the phone chooses', () async {
    expect(await chosen([]), isNull);
    expect(
      await chosen([
        _voice('woman', 'ar-SA', gender: _female),
        _voice('unknown', 'ar-SA', gender: null),
        _voice('english', 'en-US'),
        _voice('not here', 'ar-SA', isInstalled: false),
      ]),
      isNull,
    );
  });

  test('takes a voice of this country first, then of another one', () async {
    // Google has a Pakistani woman, but the Urdu man is from India.
    final urdu = [
      _voice('ur-pk-x-cfn-local', 'ur-PK', gender: null),
      _voice('ur-in-x-urc-local', 'ur-IN', gender: null),
      _voice('ur-in-x-urb-local', 'ur-IN', gender: null),
    ];
    expect(await chosen(urdu, languageTag: 'ur-PK'), 'ur-in-x-urb-local');
    expect(
      await chosen(urdu, languageTag: 'ur-PK', gender: _female),
      'ur-pk-x-cfn-local',
    );
    expect(await chosen([_voice('man', 'ar')]), 'man');
  });

  test('never takes Cantonese for a Mandarin text', () async {
    final list = [_voice('hong kong', 'zh-HK')];
    expect(await chosen(list, languageTag: 'zh-CN'), isNull);
  });

  test('knows the Google voices that we have heard', () async {
    final host = _Phone([
      for (final id in [
        'ar-xa-x-ard-local',
        'ar-xa-x-ard-network',
        'ar-xa-x-arz-local',
        'ar-xa-x-new-local',
        'ar-language',
      ])
        _voice(id, 'ar', gender: null),
    ]);
    final voices = await AiReadAlong(host: host).voices();
    expect(
      [for (final v in voices) v.gender],
      [_male, _male, _female, null, null],
    );
  });

  test('likes offline voices, then good voices, and no joke voices', () async {
    expect(
      await chosen([
        _voice('com.apple.speech.synthesis.voice.Bells', 'ar-SA', quality: 500),
        _voice('com.apple.eloquence.ar-SA.Rocko', 'ar-SA', quality: 500),
        _voice('online', 'ar-SA', quality: 500, needsInternet: true),
        _voice('b', 'ar-SA', quality: 400),
        _voice('a', 'ar-SA', quality: 400),
        _voice('low', 'ar-SA'),
      ]),
      'a',
    );
  });

  test('works for each language, and asks the phone only once', () async {
    final host = _Phone([_voice('en', 'en-US'), _voice('ar', 'ar-SA')]);
    final readAlong = AiReadAlong(host: host)..voiceGender = _male;
    unawaited(readAlong.speakMarkdown('One مرحبا two مرحبا'));
    for (var i = 0; i < 4; i++) {
      await pumpEventQueue();
      readAlong.onDone(host.id);
    }
    await pumpEventQueue();
    expect(
      [for (final r in host.spoken) r.voiceId],
      ['en', 'ar', 'en', 'ar'],
    );
    expect(host.asked, 2); // one time for each language
  });

  test('a voice from setVoice wins', () async {
    final host = _Phone([_voice('man', 'en-US')]);
    final readAlong = AiReadAlong(host: host)
      ..voiceGender = _male
      ..setVoice('en-US', 'my voice');
    unawaited(readAlong.speak('Hello.'));
    await pumpEventQueue();
    expect(host.spoken.single.voiceId, 'my voice');
    await readAlong.stop();
  });

  test('a change while reading starts the word again', () async {
    final host = _Phone([
      _voice('man', 'en-US'),
      _voice('woman', 'en-US', gender: _female),
    ]);
    final readAlong = AiReadAlong(host: host)..voiceGender = _male;
    unawaited(readAlong.speak('One two.'));
    await pumpEventQueue();
    readAlong.onWordRange(host.id, 4, 7);
    readAlong.voiceGender = _female;
    await pumpEventQueue();
    expect(host.texts, ['One two.', 'two.']);
    expect(host.spoken.last.voiceId, 'woman');
    await readAlong.stop();
  });

  test('stop while we look for the voice: nothing is spoken', () async {
    final host = _Phone([_voice('man', 'en-US')]);
    final readAlong = AiReadAlong(host: host)..voiceGender = _male;
    final reading = readAlong.speak('Hello.');
    await readAlong.stop();
    await reading;
    await pumpEventQueue();
    expect(host.spoken, isEmpty);
  });

  test('without a speech engine you get the normal error', () {
    final host = _Phone([], failWith: 'engine-unavailable');
    final readAlong = AiReadAlong(host: host)..voiceGender = _male;
    expect(
      readAlong.speak('Hello.'),
      throwsA(
        isA<SpeechException>()
            .having((e) => e.error, 'error', SpeechError.engineUnavailable),
      ),
    );
  });
}
