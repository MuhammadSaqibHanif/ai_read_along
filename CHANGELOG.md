## 1.0.0

The first stable version. From now on, a change that breaks your code comes only with
2.0.0. New values in an enum like `SpeechError` can come earlier, so add a `_` case to your
`switch`.

**Fixed**

* iOS: the screen could stand still for some seconds before the first word, while the iPhone loads the voice. Now this happens in the background.
* A streamed answer now looks the same as the full text. Before, some sentences were cut too early, for example after **Dr.** in bold, after a dot inside a link or a table, or in a heading like "## 1. Start".
* A list without dots at the end of its lines is read line by line while it arrives. Before, the voice waited for the end of the list.
* If the voice or the internet fails, the text that has arrived stays on the screen, and the rest of the answer still arrives.
* `speakStream` now always ends when a new text starts.
* The old voice could go on after a change of the speed or the voice, if the next text failed.
* Bold text after a number, or with a web address in it, looks right.
* `ReadAlongPlayBar` fits in very small places.

**New**

* `voiceGender`: reads with a male or a female voice. `PhoneVoice.gender` tells you what a voice is, or null if nobody knows. On Android, it works for the voices of Google in Arabic, Urdu and American English.
* An AI chat example with BLoC. It reads each answer while it arrives.
* An example page that says hello in 10 languages.
* README: what does not work on every phone, and a guide if you come from `flutter_tts`.
* `DESIGN.md` explains how the package works inside.

Tested on a real Android phone and on the iPhone simulator. The test on a real iPhone is
still open.

## 0.9.0

**New**

* `ReadAlongText` shows Markdown as you expect it: **bold**, *italic*, deleted text, code, headings and lists with dots. It works with streamed answers too.
* `formatStyles` changes the look of each format. With `showFormats: false`, the text looks like before.
* `Words.formats`: which pieces of a part are bold, a heading and so on, if you draw the text yourself.
* Screen readers can jump from heading to heading.
* `sayAs`: words that the voice says in another way, for example "peace be upon him" for ﷺ, or "sequel" for SQL. The screen shows the text as it is, and the highlight stays on it.
* `AiReadAlong.partsOfHtml`: reads an HTML page, for example an article. It keeps paragraphs, bold text, headings, lists, tables and code. With `hide` you take out elements like a menu.
* `silent` in `partsOfHtml`, and `Words.silent`: text that is on the screen, but the voice does not read it.

**Changed**

* The package now uses the `html` package of the Dart team.

## 0.8.0

**New**

* Phone calls: the voice pauses, and goes on from the same word when the call ends. With `resumeAfterInterruption = false` it stays paused.
* `audioMode`: music pauses while the voice reads (the default), gets quieter, or plays on. With `ReadAlongAudioMode.manual` the package never changes the sound settings of your app. Use it if your app has its own player.
* `state`: one value to listen to: idle, preparing, speaking, paused, completed or failed. With `state.value.isReading` you can show a play or a pause button.
* `error`: why the last reading failed.
* `nextSentence()` and `previousSentence()`, also while the reading is paused.
* `ReadAlongPlayBar`: a ready bar with play, pause, next and previous sentence, and speed. It works with every design and with screen readers.
* `ReadAlongTextController`: tells you when the user has scrolled away from the spoken word, and scrolls back to it. `ReadAlongPlayBar` has a button for it.
* `whenInBackground`: read on, pause or stop when the user leaves the app or locks the phone.
* `SpeechError.audioBusy`: the voice cannot start during a phone call. The reading stays paused, so you can call `resume` later.

**Fixed**

* Android: music did not stop, so it played together with the voice.
* iOS: other apps could not go on with their music after the reading, and your app did not get its own sound settings back.
* iOS: the voice stops when Flutter closes, like on Android.

**Changed**

* `SpeechError` has a new value. If your code has a `switch` over `SpeechError`, add a `_` case.

## 0.7.0

**New**

* 15 more writing systems, each with its own voice: Russian, Greek, Hebrew, Hindi, Bengali, Punjabi, Gujarati, Tamil, Telugu, Kannada, Malayalam, Thai, Chinese, Japanese and Korean. Before, the English voice tried to read them.
* `VoiceMap(skipMissingVoices: true)`: if the phone has no voice for one language, the voice goes on with the next part.
* `showMissingVoiceDialog`: a ready dialog that helps the user to get a missing voice. It opens the download screen on Android, and closes by itself when the voice is ready. You can change all words.
* `SpeechException.isVoiceMissing`: true if only the voice for this language is missing.
* `voiceStatus(languageTag)`: is the voice ready, does it need a download, or is it not supported?
* `openVoiceDownload()`: opens the download screen on Android.
* `voices()`: the list of voices on the phone, with quality and "needs internet".
* `setVoice(languageTag, voiceId)`: chooses a voice for a language.
* `pitch` and `volume`. Like `speed`, you can change them while the voice reads.
* `firstReadyLanguage(['bs-BA', 'hr-HR'])`: finds the first language that the phone can speak.
* `SpeechError.noInternet`: the voice needs the internet, but the phone could not reach it.

**Fixed**

* Markdown: `5 * 3` and `file_name` keep their signs. Pictures, tables, quotes, tasks, `~~old~~`, `_word_`, rulers, footnotes and numbered links are clean now. Code stays as it is.
* `speakStream` cleans an answer like `speakMarkdown` does, also when a code block or a table arrives in many pieces.
* The signs `×` and `÷` no longer change the voice.
* Android: when a voice is not downloaded, you now get `voiceNotInstalled`, not `synthesisFailed`.
* `ReadAlongText` no longer needs Material, so it works with every design and with the newest Flutter. It looks at the color of the text to choose the highlight for light or dark.
* Android: after an emoji, the highlight was on the wrong letters, and the text on the screen could change to `�`. Some Android voices count letters in a different way than Dart.

**Changed**

* A web address is shortened to the name of the site: `https://dart.dev/guides` is "dart.dev", on the screen and for the voice.
* Emojis are shown, but the voice does not read them.
* `Script` has 15 new values. If your code has a `switch` over `Script`, add a `_` case.
* A text in one of the new writing systems now needs a voice for it. If the voice is missing, you get a `SpeechException`, as with Arabic before.
* Android: if the phone wants to use an online voice, the package takes a downloaded voice of the same language when there is one.

## 0.6.0

**New**

* `ReadAlongText`: a ready widget. It highlights the spoken word and its sentence, scrolls with the voice, and starts to read from the word that the user taps. It works with dark mode, large text, and text from right to left.
* `speakMarkdown(text)`: cleans a text, cuts it into sentences and reads it. `AiReadAlong.partsOf(text)` gives you the same parts.
* `speed`: from 0.5 to 2.0. You can change it while the voice reads. On iOS the values are measured, so 1.5 is close to 1.5 times faster.
* `VoiceMap(skip: {Script.arabic})`: shows a writing system but does not read it, for example Quran verses.
* `speakFrom(part, offset: ...)`: jumps to another place. `speakParts` can also start later, with `startPart` and `startOffset`.
* `currentPart`, `currentWord` and `partStarts`: know what is read now, also on phones that do not report single words.
* `Words.textBefore`: the spaces and new lines in front of a part, so you can draw the text as it was.

**Changed**

* `partsChanged` now also fires when `speakParts` starts a new text.
* `speakStream` makes a longer pause between two paragraphs than between two sentences.
* Two `Words` or two `Pause` parts with the same values are now equal.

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
