import 'dart:async';

import 'src/messages.g.dart';
import 'src/model/voice_map.dart';
import 'src/model/speech_part.dart';
import 'ai_read_along_platform_interface.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/model/voice_map.dart';
export 'src/model/speech_part.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';

// Records: a small bundle of values, here (start, end).
typedef WordRange = ({int start, int end});

// Same, plus the index of the part that is speaking now.
typedef PartRange = ({int part, int start, int end});

class AiReadAlong implements ReadAlongFlutterApi {
  AiReadAlong() {
    // Tell Pigeon: "the phone's calls come to this object".
    ReadAlongFlutterApi.setUp(this);
  }

  // The "waiter": it calls the Kotlin "kitchen" through Pigeon.
  final ReadAlongHostApi _host = ReadAlongHostApi();
  final _words = StreamController<WordRange>.broadcast();
  final _partRanges = StreamController<PartRange>.broadcast();
  final _done = StreamController<void>.broadcast();
  bool _stopped = false;
  int _currentPart = 0;

  // The app listens to these to highlight the word.
  Stream<WordRange> get wordRanges => _words.stream;
  Stream<PartRange> get partRanges => _partRanges.stream;
  Stream<void> get done => _done.stream;

  Future<void> speak(String text, {String languageTag = 'en-US'}) {
    return _host.speak(SpeakRequest(text: text, languageTag: languageTag));
  }

  Future<void> stop() async {
    _stopped = true;
    await _host.stop();
    // A stopped voice may not send done, so we release the waiting loop.
    _done.add(null);
  }

  @override
  void onWordRange(int start, int end) {
    _words.add((start: start, end: end));
    _partRanges.add((part: _currentPart, start: start, end: end));
  }

  @override
  void onDone() => _done.add(null);

  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }

  // Plays the parts one by one, each part with the voice for its script.
  Future<void> speakParts(
    List<SpeechPart> parts, {
    VoiceMap voiceMap = const VoiceMap(),
  }) async {
    _stopped = false;
    try {
      for (var i = 0; i < parts.length; i++) {
        if (_stopped) return;
        switch (parts[i]) {
          case Words(:final text, :final script):
            _currentPart = i;
            final finished = done.first; // listen BEFORE we start speaking
            await speak(text, languageTag: voiceMap.tagFor(script));
            await finished;
          case Pause(:final duration):
            await Future<void>.delayed(duration);
        }
      }
    } finally {
      _currentPart = 0;
    }
  }
}
