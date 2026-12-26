/// Speaks text and streamed AI answers, and reports every spoken word,
/// so your app can highlight it.
///
/// Start with [AiReadAlong] for the voice and [ReadAlongText] for the text on
/// the screen.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'src/messages.g.dart';
import 'src/model/background_watcher.dart';
import 'src/model/phone_voice.dart';
import 'src/model/read_along_background.dart';
import 'src/model/read_along_state.dart';
import 'src/model/say_as.dart';
import 'src/model/speech_exception.dart';
import 'src/model/speech_part.dart';
import 'src/model/voice_genders.dart';
import 'src/model/voice_map.dart';
import 'src/text/add_formats.dart';
import 'src/text/add_silence.dart';
import 'src/text/html_reader.dart';
import 'src/text/letter_count.dart';
import 'src/text/long_text_cutter.dart';
import 'src/text/markdown_cleaner.dart';
import 'src/text/script.dart';
import 'src/text/segmenter.dart';
import 'src/text/sentence_buffer.dart';
import 'src/text/sentence_starts.dart';
import 'src/text/spoken_text.dart';
import 'src/text/text_splitter.dart';

export 'src/text/script.dart';
export 'src/text/segmenter.dart';
export 'src/text/sentence_buffer.dart';
export 'src/messages.g.dart' show ReadAlongAudioMode, VoiceGender, VoiceStatus;
export 'src/model/phone_voice.dart';
export 'src/model/read_along_background.dart';
export 'src/model/read_along_state.dart';
export 'src/model/say_as.dart';
export 'src/model/voice_map.dart';
export 'src/model/speech_exception.dart';
export 'src/model/speech_part.dart';
export 'src/model/text_format.dart';
export 'src/text/text_cleaner.dart';
export 'src/text/text_splitter.dart';
export 'src/text/script_detector.dart';
export 'src/widget/missing_voice_dialog.dart';
export 'src/widget/read_along_play_bar.dart';
export 'src/widget/read_along_text.dart';

/// The place of one spoken word: `text.substring(range.start, range.end)`.
typedef WordRange = ({int start, int end});

/// The place of one spoken word inside one part.
///
/// `part` is the index in [AiReadAlong.parts]. `start` and `end` are
/// positions in the text of that part.
typedef PartRange = ({int part, int start, int end});

/// Reads text aloud with the voice of the phone and reports every word.
///
/// ```dart
/// final readAlong = AiReadAlong();
/// await readAlong.speakMarkdown('Hello **world**');
/// ```
///
/// Use [ReadAlongText] to show the text with the highlight.
///
/// * [speakMarkdown] reads a normal text or a Markdown text.
/// * [partsOfHtml] takes the text out of an HTML page, for [speakParts].
/// * [speak] reads one text with one voice.
/// * [speakParts] reads a list of parts, each with its own voice.
/// * [speakStream] reads an AI answer while it is still arriving.
///
/// The phone has only one voice. If a second [AiReadAlong] starts to read,
/// the first one stops. Call [dispose] when your screen closes.
class AiReadAlong implements ReadAlongFlutterApi {
  /// Creates a reader. Create it after the app has started, for example in
  /// `initState`.
  ///
  /// [host] is only for tests. Normal apps do not need it.
  AiReadAlong({ReadAlongHostApi? host}) : _host = host ?? ReadAlongHostApi();

  // The phone has one voice, so one object at a time gets its events.
  static AiReadAlong? _owner;
  bool _disposed = false;
  bool _closing = false; // the screen closes, so nobody needs the state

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

  /// Stops the voice and closes all streams.
  ///
  /// Call this in the `dispose` of your screen. After this, you cannot use the
  /// object again.
  Future<void> dispose() async {
    if (_disposed) return;
    _closing = true;
    _background?.dispose();
    _background = null;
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
      _partStarts.close(),
    ]);
    _state.dispose();
  }

  /// Asks the phone if it knows [languageTag], for example `ur-PK`.
  ///
  /// Some Android phones say yes before the voice is downloaded. To be sure,
  /// use [voiceStatus].
  ///
  /// Throws a [SpeechException] if the phone has no speech engine.
  Future<bool> isLanguageAvailable(String languageTag) =>
      _ask(() => _host.isLanguageAvailable(languageTag), languageTag);

  /// Asks the phone if the voice for [languageTag] is ready to speak.
  ///
  /// ```dart
  /// switch (await readAlong.voiceStatus('ur-PK')) {
  ///   case VoiceStatus.ready:
  ///     await readAlong.speak(text, languageTag: 'ur-PK');
  ///   case VoiceStatus.needsDownload:
  ///     await readAlong.openVoiceDownload();
  ///   case VoiceStatus.notSupported:
  ///     showMessage('This phone has no Urdu voice.');
  /// }
  /// ```
  ///
  /// Throws a [SpeechException] if the phone has no speech engine.
  Future<VoiceStatus> voiceStatus(String languageTag) =>
      _ask(() => _host.voiceStatus(languageTag), languageTag);

  /// The first language in [languageTags] that is ready to speak, or null.
  ///
  /// Some languages are close, so another voice can help:
  ///
  /// ```dart
  /// final tag = await readAlong.firstReadyLanguage(['bs-BA', 'hr-HR']);
  /// ```
  ///
  /// The package never changes the language by itself.
  ///
  /// Throws a [SpeechException] if the phone has no speech engine.
  Future<String?> firstReadyLanguage(List<String> languageTags) async {
    for (final tag in languageTags) {
      if (await voiceStatus(tag) == VoiceStatus.ready) return tag;
    }
    return null;
  }

  /// All voices of the phone, also the ones that are not downloaded yet.
  ///
  /// With [language], for example `ur`, you get only the voices for it.
  /// The list can be empty: some speech engines do not share it.
  ///
  /// Throws a [SpeechException] if the phone has no speech engine.
  Future<List<PhoneVoice>> voices({String? language}) async {
    final all = await _ask(_host.voices, language);
    final wanted = language?.toLowerCase();
    return [
      for (final v in all)
        if (wanted == null ||
            v.languageTag.toLowerCase() == wanted ||
            v.languageTag.toLowerCase().startsWith('$wanted-'))
          PhoneVoice(
            id: v.id,
            name: v.name,
            languageTag: v.languageTag,
            quality: v.quality,
            needsInternet: v.needsInternet,
            isInstalled: v.isInstalled,
            gender: v.gender ?? genderOfGoogleVoice(v.id),
          ),
    ];
  }

  /// Opens the screen where the user can download voices. Android only.
  ///
  /// Returns false if there is no such screen, and always on iOS. Then tell
  /// the user what to do. The phone does not say if the user downloaded a
  /// voice, so ask [voiceStatus] again when the app is back on the screen.
  ///
  /// Throws a [SpeechException] if the phone has no speech engine.
  Future<bool> openVoiceDownload() => _ask(_host.openVoiceDownload, null);

  // Asks the phone, and turns its error into a SpeechException.
  Future<T> _ask<T>(Future<T> Function() question, String? languageTag) async {
    try {
      return await question();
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
  final _partStarts = StreamController<int>.broadcast();

  // What we are playing now.
  List<SpeechPart> _parts = <SpeechPart>[];
  VoiceMap _voiceMap = const VoiceMap();
  bool _stopped = false;
  int _currentPart = 0;

  // A long text is spoken in pieces, and the phone counts from 0 in each one.
  // _offset moves its numbers back to the full text in _spoken.
  int _offset = 0;
  SpokenText _spoken = SpokenText.empty; // what the voice says now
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
  String _gap = ''; // what comes before the next sentence, mostly spaces
  var _cleaner = MarkdownCleaner(); // remembers an open code block
  LetterCount _letters = const LetterCount(); // is it Japanese or Chinese?

  // Pause remembers where to continue.
  bool _paused = false;
  bool _pausedInWords = false;
  int _resumePart = 0;
  int _resumeOffset = 0;

  /// What the voice does now: reading, paused, finished and so on.
  ///
  /// ```dart
  /// ValueListenableBuilder(
  ///   valueListenable: readAlong.state,
  ///   builder: (context, state, _) => IconButton(
  ///     icon: Icon(state.isReading ? Icons.pause : Icons.play_arrow),
  ///     onPressed: state.isReading
  ///         ? readAlong.pause
  ///         : state == ReadAlongState.paused
  ///             ? readAlong.resume
  ///             : () => readAlong.speakMarkdown(text),
  ///   ),
  /// )
  /// ```
  ValueListenable<ReadAlongState> get state => _state;
  final _state = ValueNotifier(ReadAlongState.idle);

  void _setState(ReadAlongState value) {
    if (!_closing) _state.value = value;
  }

  /// Why the last reading failed, or null. A new reading clears it.
  ///
  /// The method that started the reading throws the same error.
  SpeechException? get error => _error;
  SpeechException? _error;

  /// What happens to other sound, for example music, while the voice reads.
  ///
  /// Use [ReadAlongAudioMode.manual] if your app has its own audio player. Then
  /// the package never changes the sound settings of your app. A change works
  /// from the next sentence.
  ///
  /// On Android, the phone tells us about a phone call only with
  /// [ReadAlongAudioMode.pauseOthers] and [ReadAlongAudioMode.duckOthers].
  ReadAlongAudioMode audioMode = ReadAlongAudioMode.pauseOthers;

  /// True if the voice goes on by itself after a phone call or another short
  /// sound. With false, it stays paused until you call [resume].
  bool resumeAfterInterruption = true;

  /// What the voice does when the user leaves the app or locks the phone.
  ///
  /// A small window over the app, for example the control center of an iPhone,
  /// does not count.
  ReadAlongBackground get whenInBackground => _whenInBackground;
  ReadAlongBackground _whenInBackground = ReadAlongBackground.keepReading;
  set whenInBackground(ReadAlongBackground value) {
    if (_disposed) throw StateError('AiReadAlong was used after dispose()');
    _whenInBackground = value;
    _background ??= BackgroundWatcher(_onBackground);
  }

  // Tells us when the app goes to the background. null = nobody asked for it.
  BackgroundWatcher? _background;

  void _onBackground() {
    switch (_whenInBackground) {
      case ReadAlongBackground.keepReading:
        break;
      case ReadAlongBackground.pause:
        // Also after a phone call: the voice must not start in the background.
        unawaited(pause());
      case ReadAlongBackground.stop:
        if (_playing || _paused) unawaited(stop());
    }
  }

  // True if the phone paused us, not the user.
  bool _interrupted = false;

  /// The phone calls this when something else needs the sound, for example a
  /// phone call. Do not call it yourself.
  @override
  @visibleForTesting
  void onAudioLost() {
    if (!_playing || _paused) return;
    unawaited(pause());
    _interrupted = true;
  }

  /// The phone calls this when the sound is free again. Do not call it yourself.
  @override
  @visibleForTesting
  void onAudioBack() {
    final goOn = _interrupted && _paused && resumeAfterInterruption;
    _interrupted = false;
    // Nobody waits for this reading, so [state] and [error] report a problem.
    if (goOn) resume().ignore();
  }

  // Other apps can have the sound again. If this fails, reading still worked.
  void _releaseAudio() {
    if (_owner == this) _host.releaseAudio().ignore();
  }

  /// The slowest [speed].
  static const double minSpeed = 0.5;

  /// The fastest [speed].
  static const double maxSpeed = 2;

  /// How fast the voice reads. 1.0 is normal, 1.5 is faster, 0.75 is slower.
  ///
  /// You can change it at any time, from [minSpeed] to [maxSpeed]. During
  /// reading, the voice starts the current word again with the new speed.
  /// The speed stays the same for the next texts.
  ///
  /// The real speed depends on the voice. An iPhone cannot read slower than
  /// about 0.6.
  ///
  /// With a slider, set it in `onChangeEnd`, not in `onChanged`. If not, the
  /// voice starts again many times while the finger moves.
  double get speed => _speed;
  double _speed = 1;
  set speed(double value) {
    if (!(value >= minSpeed && value <= maxSpeed)) {
      throw ArgumentError.value(
        value,
        'speed',
        'must be from $minSpeed to $maxSpeed',
      );
    }
    if (value == _speed) return;
    _speed = value;
    _startWordAgain();
  }

  /// How high the voice sounds. 1.0 is normal, 0.5 is low, 2.0 is high.
  ///
  /// Like [speed], you can change it at any time.
  double get pitch => _pitch;
  double _pitch = 1;
  set pitch(double value) {
    if (!(value >= 0.5 && value <= 2)) {
      throw ArgumentError.value(value, 'pitch', 'must be from 0.5 to 2.0');
    }
    if (value == _pitch) return;
    _pitch = value;
    _startWordAgain();
  }

  /// How loud the voice is, compared to the volume of the phone.
  /// 1.0 is normal, 0.0 is silent.
  ///
  /// Like [speed], you can change it at any time.
  double get volume => _volume;
  double _volume = 1;
  set volume(double value) {
    if (!(value >= 0 && value <= 1)) {
      throw ArgumentError.value(value, 'volume', 'must be from 0.0 to 1.0');
    }
    if (value == _volume) return;
    _volume = value;
    _startWordAgain();
  }

  // The voices that the app has chosen: language -> voice id.
  final _voiceIds = <String, String>{};

  /// Chooses a voice for all texts in [languageTag].
  ///
  /// Take the [voiceId] from [voices]. With null, the phone chooses again.
  /// If the user removes the voice from the phone, the phone chooses too.
  ///
  /// ```dart
  /// final all = await readAlong.voices(language: 'en');
  /// final offline = all.where((v) => v.isInstalled && !v.needsInternet);
  /// readAlong.setVoice('en-US', offline.first.id);
  /// ```
  ///
  /// Use the same tag as in your [VoiceMap] or in [speak]. You can call it
  /// during reading: the voice starts the current word again.
  void setVoice(String languageTag, String? voiceId) {
    final key = languageTag.toLowerCase();
    if (_voiceIds[key] == voiceId) return;
    if (voiceId == null) {
      _voiceIds.remove(key);
    } else {
      _voiceIds[key] = voiceId;
    }
    if (_languageTag?.toLowerCase() == key) _startWordAgain();
  }

  /// Male or female? With null, the phone chooses.
  ///
  /// ```dart
  /// readAlong.voiceGender = VoiceGender.male;
  /// ```
  ///
  /// It works for all languages. If the phone has no such voice for a language,
  /// or nobody knows its gender, the phone chooses the voice for this language.
  /// To check it before you read, look at [PhoneVoice.gender] in [voices].
  /// A voice from [setVoice] always wins.
  ///
  /// You can change it while the voice reads.
  VoiceGender? get voiceGender => _voiceGender;
  VoiceGender? _voiceGender;
  set voiceGender(VoiceGender? value) {
    if (value == _voiceGender) return;
    _voiceGender = value;
    _genderVoices.clear();
    _startWordAgain();
  }

  // The voices that we found for [voiceGender]: language -> voice id.
  // null = this language has no such voice.
  final _genderVoices = <String, String?>{};

  // True if we must look for a voice first.
  bool _needsGenderVoice(String languageTag) {
    final key = languageTag.toLowerCase();
    return _voiceGender != null &&
        !_voiceIds.containsKey(key) &&
        !_genderVoices.containsKey(key);
  }

  Future<void> _findGenderVoice(String languageTag) async {
    final gender = _voiceGender;
    if (gender == null) return;
    String? id;
    try {
      final all = await voices();
      id = findVoice(all, languageTag: languageTag, gender: gender)?.id;
    } on SpeechException {
      // Without a speech engine, the next speak gives the error.
    }
    if (gender == _voiceGender) _genderVoices[languageTag.toLowerCase()] = id;
  }

  /// Words that the voice says in another way. The screen shows the text as it
  /// is, and the highlight stays on it.
  ///
  /// ```dart
  /// readAlong.sayAs = const [
  ///   SayAs('ﷺ', 'peace be upon him', language: 'en'),
  ///   SayAs('SQL', 'sequel'),
  ///   SayAs('km', 'kilometers', language: 'en'),
  /// ];
  /// ```
  ///
  /// If two rules have the same text, the last one wins. A change works from
  /// the next sentence.
  List<SayAs> get sayAs => _sayAs;
  List<SayAs> _sayAs = const [];
  set sayAs(List<SayAs> value) => _sayAs = List.unmodifiable(value);

  // The voice reads the current word again, with the new settings.
  void _startWordAgain() {
    if (_speaking == null) return; // the next text uses the new settings
    _speakAgain = true; // the play loop sees it
    _endUtterance();
  }

  // After a change of the settings, the voice still reads the old text until
  // the new one starts. If the new one fails, we must stop the old one.
  void _stopOldVoice() {
    if (_owner == this) _host.stop().ignore();
  }

  // True if the play loop must speak again from the current word.
  bool _speakAgain = false;

  /// Sends the place of each word when the voice speaks it. Use it with [speak].
  ///
  /// Android sends words from Android 8 (API 26). Older phones only speak.
  Stream<WordRange> get wordRanges => _words.stream;

  /// Like [wordRanges], but also tells you which part is speaking.
  /// Use it with [speakParts] and [speakStream].
  Stream<PartRange> get partRanges => _partRanges.stream;

  /// Fires when the voice starts a new part. The number is an index in [parts].
  ///
  /// It also works on phones that do not report single words.
  Stream<int> get partStarts => _partStarts.stream;

  /// The part that is read now, or null when nothing is read.
  /// It stays after [pause].
  int? get currentPart => _readingPart;
  int? _readingPart;

  /// The word that is spoken now, or null. It stays after [pause].
  PartRange? get currentWord => _currentWord;
  PartRange? _currentWord;

  /// Fires once when reading ends: after the last word, after [stop], or after
  /// an error. It does not fire after [pause].
  Stream<void> get done => _done.stream;

  /// True after [pause], until [resume], [stop] or a new text.
  bool get isPaused => _paused;

  /// The parts we are reading now. This list cannot be changed.
  ///
  /// With [speakStream] it grows while the answer arrives. The `part` number of
  /// [partRanges] is an index in this list.
  List<SpeechPart> get parts => List.unmodifiable(_parts);

  /// Fires when [parts] changes: a new text starts, or [speakStream] adds a
  /// new sentence. Read [parts] again when you get it.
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
      SpeakRequest(
        utteranceId: id,
        text: text,
        languageTag: languageTag,
        speed: _speed,
        pitch: _pitch,
        volume: _volume,
        voiceId: _voiceIds[languageTag.toLowerCase()] ??
            _genderVoices[languageTag.toLowerCase()],
        audioMode: audioMode,
      ),
    )
        .then((_) {
      if (id == _utterance) _setState(ReadAlongState.speaking);
    }).catchError((Object e, StackTrace s) {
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

  /// Reads [text] with the voice for [languageTag], for example `en-US`.
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  /// Throws a [SpeechException] if the phone cannot speak.
  Future<void> speak(String text, {String languageTag = 'en-US'}) =>
      speakParts([Words(text, Script.other, languageTag)]);

  /// Stops the voice and forgets the position. An open stream ends too.
  Future<void> stop() async {
    final wasReading = _playing || _paused;
    _session++; // an open stream stops reading
    _stopReadingStream();
    _stopped = true;
    _paused = false; // a stopped answer cannot be resumed
    _interrupted = false;
    _streaming = false;
    _playing = false; // so pause() right after stop() does nothing
    _clearPosition();
    _endUtterance();
    _notify();
    _setState(ReadAlongState.idle);
    // Never stop a voice that belongs to another object.
    if (_owner == this) {
      final stopped = _host.stop();
      _releaseAudio();
      await stopped;
    }
    if (wasReading && !_done.isClosed) _done.add(null);
  }

  /// The phone calls this for every word. Do not call it yourself.
  @override
  @visibleForTesting
  void onWordRange(int utteranceId, int start, int end) {
    if (utteranceId != _utterance) return;
    var s = _spoken.startOf(start + _offset);
    var e = _spoken.endOf(end + _offset);
    // Never give half an emoji to the app: it breaks the text on the screen.
    if (_insideEmoji(s)) s--;
    if (_insideEmoji(e)) e++;
    _lastStart = s;
    _words.add((start: s, end: e));
    final word = _currentWord = (part: _currentPart, start: s, end: e);
    _partRanges.add(word);
  }

  // Dart saves an emoji as two halves. True if [index] is between them.
  bool _insideEmoji(int index) {
    final part = _parts[_currentPart];
    if (part is! Words || index <= 0 || index >= part.text.length) return false;
    return (part.text.codeUnitAt(index - 1) & 0xFC00) == 0xD800 &&
        (part.text.codeUnitAt(index) & 0xFC00) == 0xDC00;
  }

  /// The phone calls this when a text is finished. Do not call it yourself.
  @override
  @visibleForTesting
  void onDone(int utteranceId) {
    if (utteranceId == _utterance) _endUtterance();
  }

  /// The phone calls this when the voice fails. Do not call it yourself.
  @override
  @visibleForTesting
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

  /// Reads a Markdown text, for example a finished AI answer.
  ///
  /// It cleans the Markdown, cuts the text into sentences, and reads every
  /// part with the voice for its script. Plain text works too.
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  /// Throws a [SpeechException] if the phone cannot speak.
  Future<void> speakMarkdown(
    String markdown, {
    VoiceMap voiceMap = const VoiceMap(),
  }) =>
      speakParts(partsOf(markdown), voiceMap: voiceMap);

  /// Cleans a Markdown text and cuts it into parts for [speakParts].
  ///
  /// The parts remember what was bold, a heading and so on. See
  /// [Words.formats].
  static List<SpeechPart> partsOf(String markdown) {
    final clean = MarkdownCleaner().add(markdown);
    return addFormats(const Segmenter().segment(clean.text), clean.formats);
  }

  /// Takes the text out of an HTML page and cuts it into parts for
  /// [speakParts] and `ReadAlongText`.
  ///
  /// ```dart
  /// final parts = AiReadAlong.partsOfHtml(
  ///   html,
  ///   hide: 'nav, .advert',
  ///   silent: '.arabic',
  /// );
  /// ```
  ///
  /// [hide] and [silent] are CSS selectors. The text of [hide] is not shown and
  /// not read. The text of [silent] is shown, but the voice does not read it.
  /// Scripts, styles, buttons and hidden elements are never in the text.
  ///
  /// The parts remember bold text, headings, lists and code, like [partsOf].
  /// Do this one time for a page, not in every `build`.
  static List<SpeechPart> partsOfHtml(
    String html, {
    String? hide,
    String? silent,
  }) {
    final page = HtmlReader(hide: hide, silent: silent).read(html);
    return addFormats(
      addSilence(const Segmenter().segment(page.text), page.silent),
      page.formats,
    );
  }

  /// Reads the [parts] one by one, each with the voice for its script.
  ///
  /// Get the parts from [partsOf], [partsOfHtml] or [Segmenter]. [voiceMap] chooses the
  /// voices. To start later in the text, set [startPart] (an index in [parts])
  /// and [startOffset] (a position in the text of that part).
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  /// Throws a [SpeechException] if the phone cannot speak.
  Future<void> speakParts(
    List<SpeechPart> parts, {
    VoiceMap voiceMap = const VoiceMap(),
    int startPart = 0,
    int startOffset = 0,
  }) {
    _takeVoice();
    _session++;
    _stopReadingStream();
    _parts = List.of(parts); // our own list, so we can change it
    _voiceMap = voiceMap;
    _missingTags.clear();
    _genderVoices.clear(); // maybe the phone has new voices now
    _streaming = false;
    final playing = _jump(startPart, startOffset);
    if (!_partsChanged.isClosed) _partsChanged.add(null);
    return playing;
  }

  /// Jumps to another place in [parts] and reads from there.
  ///
  /// [part] is an index in [parts], and [offset] is a position in the text of
  /// that part. It works while reading, after [pause], and after the end. An
  /// open [speakStream] keeps collecting text.
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  Future<void> speakFrom(int part, {int offset = 0}) {
    RangeError.checkValidIndex(part, _parts, 'part');
    _takeVoice();
    return _jump(part, offset);
  }

  /// Jumps to the next sentence.
  ///
  /// If the reading is paused, it stays paused, and [resume] starts at the new
  /// place. Does nothing at the last sentence, or when nothing is read.
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  Future<void> nextSentence() {
    final (part, offset) = _place;
    for (final start in _sentenceStarts()) {
      if (start.$1 > part || (start.$1 == part && start.$2 > offset)) {
        return _moveTo(start);
      }
    }
    return Future<void>.value();
  }

  /// Starts the current sentence again. If the voice has only just started it,
  /// jumps to the sentence before, like the back button of a music player.
  ///
  /// If the reading is paused, it stays paused, and [resume] starts at the new
  /// place. Does nothing when nothing is read.
  ///
  /// Completes when reading ends, also after [pause] and [stop].
  Future<void> previousSentence() {
    final (part, offset) = _place;
    final before = [
      for (final start in _sentenceStarts())
        if (start.$1 < part || (start.$1 == part && start.$2 <= offset)) start,
    ];
    if (before.isEmpty) return Future<void>.value();
    final current = before.last;
    // About one or two words.
    final justStarted = current.$1 == part && offset - current.$2 <= 10;
    return _moveTo(
      justStarted && before.length > 1 ? before[before.length - 2] : current,
    );
  }

  // Where the voice is now, or where it goes on after a pause.
  (int part, int offset) get _place =>
      _paused ? (_resumePart, _resumeOffset) : (_currentPart, _lastStart);

  // The places where a sentence starts, without the ones that we do not read.
  List<(int part, int offset)> _sentenceStarts() {
    final starts = <(int, int)>[];
    var isNew = true; // the next words start a sentence
    for (final (i, part) in _parts.indexed) {
      switch (part) {
        case Pause():
          isNew = true;
        case Words(:final text):
          if (_isSilent(part)) continue;
          if (isNew) starts.add((i, 0));
          starts.addAll([for (final at in laterSentenceStarts(text)) (i, at)]);
          isNew = endsSentence(text);
      }
    }
    return starts;
  }

  // The languages of this text that have no voice (VoiceMap.skipMissingVoices).
  final _missingTags = <String>{};

  // True if the voice does not read this part.
  bool _isSilent(Words part) {
    final tag = part.languageTag;
    return part.isSilent ||
        (tag == null && _voiceMap.skip.contains(part.script)) ||
        _missingTags.contains(tag ?? _voiceMap.tagFor(part.script)) ||
        SpokenText.of(
          part.text,
          languageTag: tag ?? _voiceMap.tagFor(part.script),
          rules: _sayAs,
        ).text.trim().isEmpty;
  }

  Future<void> _moveTo((int part, int offset) place) {
    final (part, offset) = place;
    if (_paused) {
      _resumePart = part;
      _resumeOffset = offset;
      _readingPart = part;
      _currentWord = null;
      _partStarts.add(part);
      return Future<void>.value();
    }
    if (!_playing) return Future<void>.value();
    return speakFrom(part, offset: offset);
  }

  // Ends what we speak now and starts a new play loop at the new place.
  Future<void> _jump(int part, int offset) {
    // Without this, the old text goes on if the new place starts with silence.
    if (_playing) unawaited(_host.stop());
    _endUtterance();
    _clearPosition();
    // Wake an old loop first, because the new one can also start to wait. The
    // old one goes on after this method, sees that it is old, and ends.
    _notify();
    return _play(fromPart: part, fromOffset: offset);
  }

  void _clearPosition() {
    _readingPart = null;
    _currentWord = null;
  }

  /// Reads text that arrives piece by piece, for example from an AI.
  ///
  /// It cleans the Markdown and speaks each sentence as soon as it is complete,
  /// while the next pieces of [chunks] are still arriving. After [pause] it
  /// keeps collecting text for [resume].
  ///
  /// Completes when the stream has ended and everything is spoken, or after
  /// [stop]. Throws a [SpeechException] if the phone cannot speak. The text
  /// still arrives then, so the user can read it on the screen.
  Future<void> speakStream(
    Stream<String> chunks, {
    VoiceMap voiceMap = const VoiceMap(),
  }) async {
    _takeVoice();
    final mySession = ++_session;
    _stopReadingStream(); // an older stream must stop reading
    _parts = <SpeechPart>[];
    if (!_partsChanged.isClosed) _partsChanged.add(null);
    _voiceMap = voiceMap;
    _missingTags.clear();
    _genderVoices.clear(); // maybe the phone has new voices now
    _streaming = true;
    _gap = '';
    _cleaner = MarkdownCleaner();
    _letters = const LetterCount();
    final playing = _jump(0, 0);

    final buffer = SentenceBuffer();
    final ended = Completer<void>(); // the stream, or the voice with an error
    void finish() {
      if (_session != mySession) return;
      _addSentence(buffer.flushRaw());
      _streaming = false;
      _notify(); // the loop can end when it has spoken everything
    }

    // We listen ourselves (not "await for"), so stop() can end the stream
    // at once, even when no new text arrives.
    final sub = chunks.listen(
      (chunk) {
        if (_session == mySession) buffer.addRaw(chunk).forEach(_addSentence);
      },
      onError: (Object error, StackTrace stack) {
        finish(); // the text that has arrived is still good
        if (!ended.isCompleted) ended.completeError(error, stack);
      },
      onDone: () {
        finish();
        if (!ended.isCompleted) ended.complete();
      },
      cancelOnError: true,
    );
    _cancelStream = () {
      if (!ended.isCompleted) ended.complete();
      return sub.cancel();
    };
    // If the voice fails, report it at once. But go on with the stream: the
    // user can still read the answer on the screen.
    playing.then<void>(
      (_) {},
      onError: (Object error, StackTrace stack) {
        if (!ended.isCompleted) ended.completeError(error, stack);
      },
    );
    await ended.future;
    await playing;
  }

  // Ends a stream that is still open (used by stop and by a new speak).
  void _stopReadingStream() {
    final cancel = _cancelStream;
    _cancelStream = null;
    if (cancel == null) return;
    // We do not wait: an AI stream that hangs can take long to close.
    cancel().ignore();
  }

  static final _emptyLine = RegExp(r'\n\s*\n');

  // Cleans one sentence, cuts it into parts and adds it to the queue.
  // [raw] still has the spaces and new lines around the sentence.
  void _addSentence(String raw) {
    final (:before, :text, :after, :formats) = _cleaner.add(raw);
    _gap += before;
    // Look at the whole answer so far: one sentence can be too short to know.
    _letters += LetterCount.of(text);
    final parts = addFormats(
      const Segmenter().segmentAs(text, japanese: _letters.isJapanese),
      formats,
    );
    if (parts.isEmpty) {
      _gap += text + after; // only signs, like "..."
      return;
    }
    // The first part gets the gap in front of the sentence.
    final first = parts.first as Words;
    _gap += first.textBefore;
    if (_parts.isEmpty) _gap = _gap.trimLeft();
    parts[0] = Words(
      first.text,
      first.script,
      first.languageTag,
      _gap,
      first.formats,
    );
    if (_parts.isNotEmpty) {
      _parts.add(
        Pause(
          _emptyLine.hasMatch(_gap)
              ? TextSplitter.paragraphPause
              : TextSplitter.sentencePause,
        ),
      );
    }
    _parts.addAll(parts);
    // Signs at the end belong to no part. Keep them for the next sentence.
    final used = parts.whereType<Words>().fold(
          first.textBefore.length - _gap.length,
          (sum, p) => sum + p.textBefore.length + p.text.length,
        );
    _gap = text.substring(used) + after;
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

  /// Stops the voice and remembers the word. Use [resume] to continue.
  ///
  /// Does nothing when nothing is speaking.
  Future<void> pause() async {
    _interrupted = false; // the user paused, so do not go on by ourselves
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
    _setState(ReadAlongState.paused);
    if (_owner == this) await _host.stop();
  }

  /// Continues after [pause], from the start of the word that was speaking.
  ///
  /// Does nothing when the reading is not paused. Completes when reading ends.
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
    _interrupted = false;
    _error = null;
    _setState(ReadAlongState.preparing);
    var ended = false; // true when we read to the end, or failed
    var failed = false;
    var onlySkipped = false; // true if we only skipped since the last pause
    var spoke = false;
    SpeechException? firstMissing; // for VoiceMap.skipMissingVoices
    final missingTags = <String>{};
    try {
      var i = fromPart;
      while (true) {
        // stopped, or a newer play started: this loop must end.
        if (_stopped || myRun != _runId) return;

        if (i >= _parts.length) {
          if (!_streaming) {
            ended = true; // nothing more will come
            if (!spoke && firstMissing != null) throw firstMissing;
            return;
          }
          // Wait for the next sentence. A pause here continues at part i.
          _currentPart = i - 1;
          _pausedInWords = false;
          _setState(ReadAlongState.preparing);
          await _waitForMore();
          continue;
        }

        _currentPart = i;
        switch (_parts[i]) {
          case Words(:final script, :final languageTag, :final isSilent)
              when isSilent ||
                  (languageTag == null && _voiceMap.skip.contains(script)) ||
                  missingTags.contains(languageTag ?? _voiceMap.tagFor(script)):
            // Do not read this part. If we already read something since the
            // last pause, the next pause is still needed.
            onlySkipped =
                i == fromPart || _parts[i - 1] is Pause || onlySkipped;
          case Words(:final text, :final script, :final languageTag):
            _pausedInWords = true;
            _readingPart = i;
            _currentWord = null;
            _partStarts.add(i);
            final wanted = i == fromPart ? fromOffset : 0;
            // Never start after the end of the text (that would crash).
            var from = wanted > text.length ? text.length : wanted;
            _lastStart = from;
            final max = _maxLength ??= await _host.maxInputLength();
            final tag = languageTag ?? _voiceMap.tagFor(script);
            do {
              _speakAgain = false;
              final spoken = SpokenText.of(
                text,
                languageTag: tag,
                from: from,
                rules: _sayAs,
              );
              for (final piece in cutLongText(spoken.text, max)) {
                if (_stopped || myRun != _runId) return;
                _spoken = spoken;
                _offset = piece.start;
                _lastStart = spoken.startOf(piece.start);
                final words = spoken.text.substring(piece.start, piece.end);
                if (words.trim().isEmpty) continue; // only emojis
                while (_needsGenderVoice(tag)) {
                  await _findGenderVoice(tag);
                  if (_stopped || myRun != _runId) return;
                }
                try {
                  await _speakAndWait(words, tag);
                  spoke = true;
                } on SpeechException catch (e) {
                  final skip = _voiceMap.skipMissingVoices && e.isVoiceMissing;
                  if (!skip) rethrow;
                  _stopOldVoice();
                  firstMissing ??= e;
                  missingTags.add(tag);
                  _missingTags.add(tag);
                  break;
                }
                if (_speakAgain) break; // the settings have changed
              }
              if (_stopped || myRun != _runId) return;
              from = _lastStart;
            } while (_speakAgain);
            // Look at this part again: now it is one that we skip.
            if (missingTags.contains(tag)) continue;
            onlySkipped = false;
          case Pause(:final duration):
            // A skipped sentence must not leave two pauses in a row.
            if (!onlySkipped) {
              _pausedInWords = false;
              await Future<void>.delayed(duration);
            }
            onlySkipped = false;
        }
        i++;
      }
    } catch (e) {
      if (myRun == _runId && e is SpeechException) {
        _error = e;
        _stopOldVoice();
        if (e.error == SpeechError.audioBusy) {
          // For example a phone call: keep the word, so the user can go on.
          _paused = true;
          _resumePart = _currentPart;
          _resumeOffset = _lastStart;
          rethrow;
        }
      }
      ended = failed = true;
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
        if (ended) {
          _clearPosition();
          _releaseAudio();
          _setState(
            failed ? ReadAlongState.failed : ReadAlongState.completed,
          );
        } else if (_paused) {
          _setState(ReadAlongState.paused);
        }
        if (ended && !_done.isClosed) _done.add(null);
      }
    }
  }
}
