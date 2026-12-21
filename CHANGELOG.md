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