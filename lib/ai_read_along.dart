import 'dart:async';

import 'package:flutter/services.dart';

import 'ai_read_along_platform_interface.dart';
import 'src/messages.g.dart';
import 'src/model/speech_exception.dart';
import 'src/model/speech_part.dart';
import 'src/model/voice_map.dart';
import 'src/text/long_text_cutter.dart';
import 'src/text/script.dart';
import 'src/text/segmenter.dart';
import 'src/text/sentence_buffer.dart';
import 'src/text/text_cleaner.dart';
import 'src/text/text_splitter.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/text/sentence_buffer.dart';
export 'src/model/voice_map.dart';
export 'src/model/speech_exception.dart';
export 'src/model/speech_part.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';

// Records: a small bundle of values, here (start, end).
typedef WordRange = ({int start, int end});

// Same, plus the index of the part that is speaking now.
typedef PartRange = ({int part, int start, int end});

class AiReadAlong implements ReadAlongFlutterApi {
  // [host] is only for tests. Normal apps use the default one.
  AiReadAlong({ReadAlongHostApi? host}) : _host = host ?? ReadAlongHostApi();

  // The phone has one voice, so one object at a time gets its events.
  static AiReadAlong? _owner;
  bool _disposed = false;

  void _takeVoice() {
    if (_disposed) throw StateError('AiReadAlong was used after dispose()');
    if (_owner == this) return;
    final old = _owner;
    _owner = null; // the old object must not stop the voice after we start
    if (old != null) {
      unawaited(old._host.stop());
      unawaited(old.stop());
    }
    _owner = this;
    ReadAlongFlutterApi.setUp(this);
  }

  // Call this when the screen closes.
  Future<void> dispose() async {
    if (_disposed) return;
    final stopped = stop();
    _disposed = true;
    await stopped;
    if (_owner == this) {
      _owner = null;
      ReadAlongFlutterApi.setUp(null);
    }
    await Future.wait([
      _words.close(),
      _partRanges.close(),
      _done.close(),
      _partsChanged.close(),
    ]);
  }

  // Ask the phone if it has a voice for this language, for example "ur-PK".
  Future<bool> isLanguageAvailable(String languageTag) async {
    try {
      return await _host.isLanguageAvailable(languageTag);
    } on PlatformException catch (e, stack) {
      Error.throwWithStackTrace(
        SpeechException.fromPlatform(e, languageTag: languageTag),
        stack,
      );
    }
  }

  // The "waiter": it calls the Kotlin/Swift "kitchen" through Pigeon.
  final ReadAlongHostApi _host;
  final _words = StreamController<WordRange>.broadcast();
  final _partRanges = StreamController<PartRange>.broadcast();
  final _done = StreamController<void>.broadcast();
  final _partsChanged = StreamController<void>.broadcast();

  // What we are playing now.
  List<SpeechPart> _parts = <SpeechPart>[];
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

  // Streaming: new sentences are added to _parts while we speak.
  // _session changes on every new speak and on stop, so an old stream
  // knows that it must stop reading.
  int _session = 0;
  bool _streaming = false; // more text may still come
  Completer<void>? _wake; // the play loop waits here for the next sentence
  Future<void> Function()? _cancelStream; // ends the open stream

  // Pause remembers where to continue.
  bool _paused = false;
  bool _pausedInWords = false;
  int _resumePart = 0;
  int _resumeOffset = 0;

  // The app listens to these to highlight the word.
  Stream<WordRange> get wordRanges => _words.stream;
  Stream<PartRange> get partRanges => _partRanges.stream;
  // Fires ONCE when reading ends: after the last part, after stop, or after
  // an error. It does not fire after pause.
  Stream<void> get done => _done.stream;

  bool get isPaused => _paused;

  // A copy of the parts we are reading now. With speakStream it grows
  // while the answer arrives. The part numbers of partRanges point into it.
  List<SpeechPart> get parts => List.unmodifiable(_parts);

  // Fires when parts were added (a new sentence of a stream is complete)
  // or the list was cleared. Read `parts` again when you get it.
  Stream<void> get partsChanged => _partsChanged.stream;

  // Every request gets its own id, so a late event cannot be mistaken.
  static int _nextId = 0;
  int _utterance = -1; // the request that speaks now (-1 = none)
  String? _languageTag; // its language, for a clear error
  Completer<void>? _speaking; // completes when that request has ended
  int? _maxLength; // the longest text the phone accepts in one request

  Future<void> _speakAndWait(String text, String languageTag) {
    final id = _utterance = ++_nextId;
    _languageTag = languageTag;
    final speaking = _speaking = Completer<void>();
    _host
        .speak(
          SpeakRequest(utteranceId: id, text: text, languageTag: languageTag),
        )
        .catchError((Object e, StackTrace s) {
          if (speaking.isCompleted) return;
          final error = e is PlatformException
              ? SpeechException.fromPlatform(e, languageTag: languageTag)
              : e;
          speaking.completeError(error, s);
        });
    return speaking.future;
  }

  // Used by onDone, pause, stop and every new play.
  void _endUtterance() {
    _utterance = -1; // late events no longer match
    final speaking = _speaking;
    _speaking = null;
    if (speaking != null && !speaking.isCompleted) speaking.complete();
  }

  // Speaks one text with one voice. Completes when reading ends
  // (also after pause and stop). Throws a SpeechException if it cannot speak.
  Future<void> speak(String text, {String languageTag = 'en-US'}) =>
      speakParts([Words(text, Script.other, languageTag)]);

  // Stops the voice and forgets the position.
  Future<void> stop() async {
    final wasReading = _playing || _paused;
    _session++; // an open stream stops reading
    _stopReadingStream();
    _stopped = true;
    _paused = false; // a stopped answer cannot be resumed
    _streaming = false;
    _playing = false; // so pause() right after stop() does nothing
    _endUtterance();
    _notify();
    // Never stop a voice that belongs to another object.
    if (_owner == this) await _host.stop();
    if (wasReading && !_done.isClosed) _done.add(null);
  }

  @override
  void onWordRange(int utteranceId, int start, int end) {
    if (utteranceId != _utterance) return;
    final s = start + _offset;
    final e = end + _offset;
    _lastStart = s;
    _words.add((start: s, end: e));
    _partRanges.add((part: _currentPart, start: s, end: e));
  }

  @override
  void onDone(int utteranceId) {
    if (utteranceId == _utterance) _endUtterance();
  }

  @override
  void onError(int utteranceId, String code, String message) {
    if (utteranceId != _utterance) return;
    _utterance = -1;
    final speaking = _speaking;
    _speaking = null;
    if (speaking != null && !speaking.isCompleted) {
      speaking.completeError(
        SpeechException.fromPlatform(
          PlatformException(code: code, message: message),
          languageTag: _languageTag,
        ),
      );
    }
  }

  Future<String?> getPlatformVersion() {
    return AiReadAlongPlatform.instance.getPlatformVersion();
  }

  // Plays the parts one by one, each part with the voice for its script.
  Future<void> speakParts(
    List<SpeechPart> parts, {
    VoiceMap voiceMap = const VoiceMap(),
  }) {
    _takeVoice();
    _session++;
    _stopReadingStream();
    _endUtterance();
    _parts = List.of(parts); // our own list, so we can change it
    _voiceMap = voiceMap;
    _streaming = false;
    final playing = _play(fromPart: 0, fromOffset: 0);
    _notify(); // wake an old loop, it will see that it is old and end
    return playing;
  }

  // Speaks text that arrives piece by piece (for example from an AI).
  // It waits for a complete sentence, then speaks it while the next
  // sentences are still arriving. Completes when the stream has ended
  // (or after stop). If you pause, it keeps collecting text for resume().
  Future<void> speakStream(
    Stream<String> chunks, {
    VoiceMap voiceMap = const VoiceMap(),
  }) async {
    _takeVoice();
    final mySession = ++_session;
    _stopReadingStream(); // an older stream must stop reading
    _endUtterance();
    _parts = <SpeechPart>[];
    if (!_partsChanged.isClosed) _partsChanged.add(null);
    _voiceMap = voiceMap;
    _streaming = true;
    final playing = _play(fromPart: 0, fromOffset: 0);
    _notify();

    final buffer = SentenceBuffer();
    final ended = Completer<void>();
    // We listen ourselves (not "await for"), so stop() can end the stream
    // at once, even when no new text arrives.
    final sub = chunks.listen(
      (chunk) {
        if (_session == mySession) buffer.add(chunk).forEach(_addSentence);
      },
      onError: (Object error, StackTrace stack) {
        if (!ended.isCompleted) ended.completeError(error, stack);
      },
      onDone: () {
        if (!ended.isCompleted) ended.complete();
      },
      cancelOnError: true,
    );
    // If the voice fails, end the stream and report it at once.
    playing.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (!ended.isCompleted) ended.completeError(error, stack);
      },
    );
    _cancelStream = () {
      if (!ended.isCompleted) ended.complete();
      return sub.cancel();
    };
    try {
      await ended.future;
      if (_session == mySession) {
        final rest = buffer.flush();
        if (rest.isNotEmpty) _addSentence(rest);
      }
    } finally {
      // We do not wait here: an AI stream that hangs can take long to close.
      unawaited(sub.cancel());
      if (_session == mySession) {
        _streaming = false;
        _notify(); // the loop can end when it has spoken everything
      }
    }
    await playing;
  }

  // Ends a stream that is still open (used by stop and by a new speak).
  void _stopReadingStream() {
    final cancel = _cancelStream;
    _cancelStream = null;
    if (cancel != null) unawaited(cancel());
  }

  // Cleans one sentence, cuts it into parts and adds it to the queue.
  void _addSentence(String sentence) {
    final parts = const Segmenter().segment(
      const TextCleaner().clean(sentence),
    );
    if (parts.isEmpty) return;
    if (_parts.isNotEmpty) _parts.add(const Pause(TextSplitter.sentencePause));
    _parts.addAll(parts);
    if (!_partsChanged.isClosed) _partsChanged.add(null);
    _notify();
  }

  void _notify() {
    final wake = _wake;
    _wake = null;
    if (wake != null && !wake.isCompleted) wake.complete();
  }

  Future<void> _waitForMore() {
    final wake = Completer<void>();
    _wake = wake;
    return wake.future;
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
    // Wake the loop, but do NOT send done: the highlight stays on the word.
    _endUtterance();
    _notify();
    if (_owner == this) await _host.stop();
  }

  // Continues after pause() from the word that was speaking.
  Future<void> resume() {
    if (!_paused) return Future<void>.value();
    _takeVoice();
    return _play(fromPart: _resumePart, fromOffset: _resumeOffset);
  }

  Future<void> _play({required int fromPart, required int fromOffset}) async {
    final myRun = ++_runId;
    _stopped = false;
    _paused = false;
    _playing = true;
    var ended = false; // true when we read to the end, or failed
    try {
      var i = fromPart;
      while (true) {
        // stopped, or a newer play started: this loop must end.
        if (_stopped || myRun != _runId) return;

        if (i >= _parts.length) {
          if (!_streaming) {
            ended = true; // nothing more will come
            return;
          }
          // Wait for the next sentence. A pause here continues at part i.
          _currentPart = i - 1;
          _pausedInWords = false;
          await _waitForMore();
          continue;
        }

        _currentPart = i;
        switch (_parts[i]) {
          case Words(:final text, :final script, :final languageTag):
            _pausedInWords = true;
            final wanted = i == fromPart ? fromOffset : 0;
            // Never start after the end of the text (that would crash).
            final from = wanted > text.length ? text.length : wanted;
            _offset = from;
            _lastStart = from;
            final max = _maxLength ??= await _host.maxInputLength();
            final tag = languageTag ?? _voiceMap.tagFor(script);
            for (final piece in cutLongText(text.substring(from), max)) {
              if (_stopped || myRun != _runId) return;
              _offset = from + piece.start;
              _lastStart = _offset;
              await _speakAndWait(
                text.substring(from + piece.start, from + piece.end),
                tag,
              );
            }
          case Pause(:final duration):
            _pausedInWords = false;
            await Future<void>.delayed(duration);
        }
        i++;
      }
    } catch (_) {
      ended = true;
      rethrow;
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
        if (ended && !_done.isClosed) _done.add(null);
      }
    }
  }
}
