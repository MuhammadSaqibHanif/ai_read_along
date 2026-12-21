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