# ai_read_along

[![pub package](https://img.shields.io/pub/v/ai_read_along.svg)](https://pub.dev/packages/ai_read_along)
[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Text to speech that highlights every word while it speaks. It reads normal text,
and it can read an AI answer aloud while the answer is still arriving.

<p align="center">
  <img src="https://raw.githubusercontent.com/MuhammadSaqibHanif/ai_read_along/main/screenshots/readme_demo.png" width="320" alt="ai_read_along demo: a Markdown answer, the clean text and a highlighted Arabic word">
</p>

- **Word highlight:** you get the start and end of every spoken word.
- **Streamed AI answers:** each sentence is spoken as soon as it is complete.
- **Clean speech:** Markdown symbols are removed, so nobody hears "star star".
- **A voice per language:** English and Arabic in one text get their own voices.
- **Pause and resume** from the same word.
- **Clear errors** when the phone has no voice for a language.

It uses the voices of the phone (`TextToSpeech` on Android, `AVSpeechSynthesizer`
on iOS). There is no server and no API key.

## Install

```sh
flutter pub add ai_read_along
```

| | You need |
|---|---|
| Flutter | 3.24 or newer |
| Android | Android 5 (API 21) or newer. Word highlight needs Android 8 (API 26) |
| iOS | iOS 12 or newer. Swift Package Manager needs Flutter 3.41 and iOS 13 |

Web and desktop are not supported yet.

## Speak and highlight

```dart
final readAlong = AiReadAlong();

readAlong.wordRanges.listen((range) {
  // The word is text.substring(range.start, range.end).
  setState(() => highlight = range);
});
readAlong.done.listen((_) {
  setState(() => highlight = null);
});

await readAlong.speak(text, languageTag: 'en-US');
```

`speak` completes when reading ends. Call `readAlong.dispose()` in the `dispose`
of your screen.

The [example app](https://github.com/MuhammadSaqibHanif/ai_read_along/blob/main/example/lib/main.dart)
shows how to draw the highlighted text.

## Read an AI answer while it arrives

```dart
// A new sentence is complete: draw the parts again.
readAlong.partsChanged.listen((_) {
  setState(() => parts = readAlong.parts);
});

// The part and the word that are spoken now.
readAlong.partRanges.listen((r) {
  setState(() => active = r); // r.part, r.start, r.end
});

// chunks is a Stream<String>, for example the text of an AI answer.
await readAlong.speakStream(chunks);
```

The Markdown is cleaned for you. `pause()` keeps collecting new text, and
`stop()` ends the stream at once.

## Mixed languages

`Segmenter` cuts a text into sentences and finds the writing system of each part.
`speakParts` then reads each part with its own voice.

```dart
final clean = const TextCleaner().clean(answer);
final parts = await const Segmenter().segmentAsync(clean);

await readAlong.speakParts(
  parts,
  voiceMap: const VoiceMap(latin: 'en-GB', arabic: 'ar-EG'),
);
```

Urdu and Arabic use the same letters. If your text is Urdu, use
`VoiceMap(arabic: 'ur-PK')`. If one page has both, give the part its own language:
`Words(text, Script.arabic, 'ur-PK')`.

## Pause, resume and stop

```dart
await readAlong.pause();  // the highlight stays on the word
readAlong.resume();       // continues from the start of that word
await readAlong.stop();   // ends the reading
```

## When a voice is missing

Not every phone has every voice. For example, iPhones usually have no Urdu
voice. Ask first, or catch the error:

```dart
if (!await readAlong.isLanguageAvailable('ur-PK')) {
  // Hide the button, or tell the user.
}

try {
  await readAlong.speak(text, languageTag: 'ur-PK');
} on SpeechException catch (e) {
  switch (e.error) {
    case SpeechError.voiceNotInstalled:
      // Android: ask the user to download the voice in the phone settings.
    case SpeechError.languageNotSupported:
      // The phone has no voice for this language.
    default:
      // e.message has the details.
  }
}
```

## Only the text tools

You can use these without the voice, for example with another speech package:

| Class | What it does |
|---|---|
| `TextCleaner` | Removes Markdown symbols |
| `Segmenter` | Cuts text into `Words` and `Pause` parts, by sentence and writing system |
| `SentenceBuffer` | Collects streamed text and gives back complete sentences |
| `ScriptDetector` | Finds the writing system of a character |

Sentences are cut correctly for numbers (`3.14`), titles (`Dr. Ali`), lists, Urdu,
Hindi, Chinese and more.

## Roadmap

- [x] Word highlight, pause and resume, streamed answers, clear errors
- [ ] A ready widget: highlight, auto-scroll and tap a word to start
- [ ] Speed control
- [ ] Help the user to download a missing voice

Do you need something else? Please open an
[issue](https://github.com/MuhammadSaqibHanif/ai_read_along/issues).

## License

MIT, see [LICENSE](LICENSE).
