import 'package:ai_read_along/src/messages.g.dart';
import 'package:flutter/services.dart';

// A fake "phone" for all tests: it speaks nothing, it only remembers
// what we asked. With [failWith] it answers every speak with that error.
class FakeHost extends ReadAlongHostApi {
  FakeHost({this.max = 4000, this.failWith});

  final int max;
  final String? failWith;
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

  @override
  Future<int> maxInputLength() async => max;

  @override
  Future<bool> isLanguageAvailable(String languageTag) async {
    final code = failWith;
    if (code != null) throw PlatformException(code: code);
    return languageTag != 'ur-PK'; // like an iPhone: no Urdu voice
  }

  List<String> get texts => spoken.map((r) => r.text).toList();

  // The number of the last request. Events must bring it back.
  int get id => spoken.last.utteranceId;
}
