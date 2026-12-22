import 'dart:async';

import 'ai_read_along_platform_interface.dart';
import 'src/messages.g.dart';
import 'src/model/speech_part.dart';
import 'src/model/voice_map.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/model/voice_map.dart';
export 'src/model/speech_part.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';
export 'src/text/sentence_buffer.dart';

// Records: a small bundle of values, here (start, end).
typedef WordRange = ({int start, int end});

// Same, plus the index of the part that is speaking now.
typedef PartRange = ({int part, int start, int end});

class AiReadAlong implements ReadAlongFlutterApi {
  // [host] is only for tests. Normal apps use the default one.
  AiReadAlong({ReadAlongHostApi? host}) : _host = host ?? ReadAlongHostApi() {
    // Tell Pigeon: "the phone's calls come to this object".
    ReadAlongFlutterApi.setUp(this);
  }

  // The "waiter": it calls the Kotlin/Swift "kitchen" through Pigeon.
  final ReadAlongHostApi _host;
  final _words = StreamController<WordRange>.broadcast();
  final _partRanges = StreamController<PartRange>.broadcast();
  final _done = StreamController<void>.broadcast();
  // Only for us: wakes the play loop. The app does not see it.
  final _finished = StreamController<void>.broadcast();

  // What we are playing now.
  List<SpeechPart> _parts = const [];
  VoiceMap _voiceMap = const VoiceMap();
  bool _stopped = false;
  int _currentPart = 0;

  // When we resume in the middle of a part, the phone counts from 0 again.
  // _offset moves its numbers back to the full part text.
  int _offset = 0;
  int _lastStart = 0; // start of the last spoken word, in the full part text

  // Only one play loop may run. A new loop gets a new number, so an old one
  // that wakes up late knows it must stop and must not touch the state.
  int _runId = 0;
  bool _playing = false;

  // Pause remembers where to continue.
  bool _paused = false;
  bool _pausedInWords = false;
  int _resumePart = 0;
  int _resumeOffset = 0;

  // The app listens to these to highlight the word.
  Stream<WordRange> get wordRanges => _words.stream;
  Stream<PartRange> get partRanges => _partRanges.stream;
  Stream<void> get done => _done.stream;

  bool get isPaused => _paused;

  Future<void> speak(String text, {String languageTag = 'en-US'}) {
    return _host.speak(SpeakRequest(text: text, languageTag: languageTag));
  }

  Future<void> stop() async {
    _stopped = true;
    _paused = false; // a stopped answer cannot be resumed
    await _host.stop();
    // A stopped voice may not send done, so we send it ourselves.
    _done.add(null);
    _finished.add(null);
  }

  @override
  void onWordRange(int start, int end) {
    final s = start + _offset;
    final e = end + _offset;
    _lastStart = s;
    _words.add((start: s, end: e));
    _partRanges.add((part: _currentPart, start: s, end: e));
  }

  @override
  void onDone() {
    _done.add(null);
    _finished.add(null);
  }

  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }

  // Plays the parts one by one, each part with the voice for its script.
  Future<void> speakParts(
    List<SpeechPart> parts, {
    VoiceMap voiceMap = const VoiceMap(),
  }) {
    _parts = parts;
    _voiceMap = voiceMap;
    return _play(fromPart: 0, fromOffset: 0);
  }

  // Stops the voice now and remembers the word. Use resume() to continue.
  Future<void> pause() async {
    if (!_playing || _paused) return; // nothing is speaking, nothing to pause
    _paused = true;
    _stopped = true;
    if (_pausedInWords) {
      // Continue from the start of the word that was speaking.
      _resumePart = _currentPart;
      _resumeOffset = _lastStart;
    } else {
      // We were in a Pause part: continue with the next part.
      _resumePart = _currentPart + 1;
      _resumeOffset = 0;
    }
    await _host.stop();
    // Wake the loop, but do NOT send done: the highlight stays on the word.
    _finished.add(null);
  }

  // Continues after pause() from the word that was speaking.
  Future<void> resume() {
    if (!_paused) return Future<void>.value();
    return _play(fromPart: _resumePart, fromOffset: _resumeOffset);
  }

  Future<void> _play({required int fromPart, required int fromOffset}) async {
    final myRun = ++_runId;
    _stopped = false;
    _paused = false;
    _playing = true;
    try {
      for (var i = fromPart; i < _parts.length; i++) {
        // stopped, or a newer play started: this loop must end.
        if (_stopped || myRun != _runId) return;
        _currentPart = i;
        switch (_parts[i]) {
          case Words(:final text, :final script):
            _pausedInWords = true;
            final wanted = i == fromPart ? fromOffset : 0;
            // Never start after the end of the text (that would crash).
            final start = wanted > text.length ? text.length : wanted;
            _offset = start;
            _lastStart = start;
            final finished = _finished.stream.first; // listen BEFORE we speak
            await speak(
              text.substring(start),
              languageTag: _voiceMap.tagFor(script),
            );
            await finished;
          case Pause(:final duration):
            _pausedInWords = false;
            await Future<void>.delayed(duration);
        }
      }
    } finally {
      // Only the newest loop cleans up.
      if (myRun == _runId) {
        _playing = false;
        // After a pause we keep the position, otherwise we start clean.
        if (!_paused) {
          _currentPart = 0;
          _offset = 0;
          _lastStart = 0;
        }
      }
    }
  }
}
