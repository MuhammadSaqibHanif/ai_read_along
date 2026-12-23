## 0.5.0

This version works with Flutter 3.24 and newer. Version 0.4.0 needed Flutter 3.47.

**Breaking changes**

* `speak()` now completes when reading ends, not when it starts. If you do not want to wait, remove the `await`.
* `done` fires once, when all parts are read. Before, it fired after every part.
* If the phone cannot speak, `speak`, `speakParts`, `speakStream` and `resume` throw a `SpeechException`. Before, nothing happened.
* `getPlatformVersion()` is removed. It never worked.

**New**

* `isLanguageAvailable('ur-PK')`: ask the phone if it has a voice.
* `SpeechException` and `SpeechError`: know why the phone cannot speak, for example `voiceNotInstalled`.
* `dispose()`: call it when your screen closes.
* `Words` has an optional `languageTag`, so one text can hold Urdu and Arabic.
* API docs for every public class and method.

**Fixed**

* Android: the first `speak()` after the app starts is no longer lost.
* Android: the package now declares that it uses the speech service, which Android 11 and newer needs.
* Android: text over 4,000 characters is cut at a space, so it is not refused.
* `pause()` and `resume()` now work after `speak()`.
* A late event from an old text can no longer move the new highlight.
* If a second `AiReadAlong` starts to read, the first one stops and sends `done`.
* `stop()` ends at once, also when the AI stream hangs.
* Sentences are cut correctly for `3.14`, `Dr. Ali`, lists, Urdu, Hindi and Chinese.
* The signs ﷺ, ﷻ and ﷽ no longer change the voice in the middle of a sentence.

## 0.4.0

* `speakStream(Stream<String>)`: speaks text that arrives in pieces. Each sentence is spoken as soon as it is complete.
* `SentenceBuffer`: collects text pieces and returns complete sentences (also works for Arabic and for numbers like 3.14).
* `parts` and `partsChanged`: read the parts that are being spoken, and get a signal when a new sentence is added.
* `stop()` ends an open stream at once, even when no new text arrives.
* `pause()` keeps collecting streamed text, and `resume()` continues.
* Example app has a Stream button that sends an answer word by word.

## 0.3.0

* `pause()`, `resume()` and `isPaused`: continue from the word that was speaking.
* The highlight stays on the word while paused. `done` is sent only when speech really ends (finished or stopped).
* `pause()` does nothing when nothing is speaking.
* Safer playback: only one play loop runs at a time, and resume never starts after the end of the text.
* Tests use a fake phone (`AiReadAlong(host: ...)`), so playback logic is tested without a device.
* Example app has Pause and Resume buttons.

## 0.2.0

* `AiReadAlong.speakParts`: reads `Segmenter` parts one by one, each with the voice for its script.
* `VoiceMap`: choose the voice language for each writing system.
* `partRanges` stream: the word range plus the index of the speaking part.
* Example app reads mixed English and Arabic text.

## 0.1.0

* `AiReadAlong.speak(text, languageTag:)` and `stop()` on Android and iOS.
* `wordRanges` and `done` streams for word highlight.
* Pigeon bridge between Dart, Kotlin and Swift.
* Example app with Speak, Stop and a yellow highlighted word.

## 0.0.1

* First preview release.
* `TextCleaner`: removes Markdown symbols.
* `TextSplitter`: splits text into words and pauses.
* `ScriptDetector` and `Segmenter`: tag each part with its writing system.
* `Segmenter.segmentAsync`: runs in a background isolate (not supported on Flutter Web).
* Native voice for Android and iOS is not included yet.
