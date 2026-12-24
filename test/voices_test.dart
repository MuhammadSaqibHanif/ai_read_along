import 'package:ai_read_along/ai_read_along.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_host.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('voiceStatus gives the answer of the phone', () async {
    final host = FakeHost();
    final readAlong = AiReadAlong(host: host);
    for (final status in VoiceStatus.values) {
      host.status = status;
      expect(await readAlong.voiceStatus('ur-PK'), status);
    }
  });

  test('without a speech engine, voiceStatus gives a clear error', () {
    final readAlong =
        AiReadAlong(host: FakeHost(failWith: 'engine-unavailable'));
    expect(
      readAlong.voiceStatus('ur-PK'),
      throwsA(
        isA<SpeechException>()
            .having((e) => e.error, 'error', SpeechError.engineUnavailable)
            .having((e) => e.languageTag, 'languageTag', 'ur-PK'),
      ),
    );
  });

  test('voices gives all voices, or only the voices of one language', () async {
    final readAlong = AiReadAlong(host: FakeHost());
    Future<List<String>> ids(String? language) async =>
        [for (final v in await readAlong.voices(language: language)) v.id];

    expect(await ids(null), hasLength(4));
    expect(await ids('ur'), ['ur-local', 'ur-network']);
    expect(await ids('ur-pk'), ['ur-local', 'ur-network']);
    expect(await ids('fr'), isEmpty);
  });

  test('a voice keeps what the phone says about it', () async {
    final readAlong = AiReadAlong(host: FakeHost());
    final [local, network] = await readAlong.voices(language: 'ur');
    expect((local.isInstalled, local.needsInternet), (false, false));
    expect((network.isInstalled, network.needsInternet), (true, true));
    expect(local.languageTag, 'ur-PK');
    expect(local.quality, 300);
  });

  test('openVoiceDownload tells if a screen was opened', () async {
    expect(await AiReadAlong(host: FakeHost()).openVoiceDownload(), isFalse);
  });

  test('the app sees why the voice failed', () async {
    for (final (code, error) in [
      ('voice-not-installed', SpeechError.voiceNotInstalled),
      ('no-internet', SpeechError.noInternet),
      ('synthesis-failed', SpeechError.synthesisFailed),
    ]) {
      final host = FakeHost();
      final readAlong = AiReadAlong(host: host);
      final reading = expectLater(
        readAlong.speak('Zdravo', languageTag: 'bs-BA'),
        throwsA(isA<SpeechException>().having((e) => e.error, 'error', error)),
      );
      await pumpEventQueue();
      readAlong.onError(host.id, code, 'Android speech error -7');
      await reading;
    }
  });
}
