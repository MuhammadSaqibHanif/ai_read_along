import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/services.dart';

// A fake "phone" for all tests: it speaks nothing, it only remembers
// what we asked. With [failWith] it answers every speak with that error.
class FakeHost extends ReadAlongHostApi {
  FakeHost({this.max = 4000, this.failWith});

  final int max;
  String? failWith;
  final spoken = <SpeakRequest>[];
  int stops = 0;

  @override
  Future<void> speak(SpeakRequest request) async {
    final code = failWith;
    if (code != null) throw PlatformException(code: code);
    spoken.add(request);
  }

  @override
  Future<void> stop() async => stops++;

  int releases = 0;

  @override
  Future<void> releaseAudio() async => releases++;

  @override
  Future<int> maxInputLength() async => max;

  @override
  Future<bool> isLanguageAvailable(String languageTag) async {
    final code = failWith;
    if (code != null) throw PlatformException(code: code);
    return languageTag != 'ur-PK'; // like an iPhone: no Urdu voice
  }

  VoiceStatus status = VoiceStatus.ready;
  final statusOf = <String, VoiceStatus>{}; // for single languages

  @override
  Future<VoiceStatus> voiceStatus(String languageTag) async {
    final code = failWith;
    if (code != null) throw PlatformException(code: code);
    return statusOf[languageTag] ?? status;
  }

  @override
  Future<List<VoiceData>> voices() async => [
        for (final (id, tag, internet, installed) in [
          ('ur-local', 'ur-PK', false, false),
          ('ur-network', 'ur-PK', true, true),
          ('urdu-like', 'urx', false, true), // another language
          ('en-local', 'en-US', false, true),
        ])
          VoiceData(
            id: id,
            name: id,
            languageTag: tag,
            quality: 300,
            needsInternet: internet,
            isInstalled: installed,
          ),
      ];

  @override
  Future<bool> openVoiceDownload() async => false; // like an iPhone

  List<String> get texts => spoken.map((r) => r.text).toList();

  // The number of the last request. Events must bring it back.
  int get id => spoken.last.utteranceId;
}
