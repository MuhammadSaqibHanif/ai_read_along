# ai_read_along

[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Speak streamed AI answers with word highlight and a voice per language part.

> **Status: v0.4.0 preview.** Speak, word highlight, a voice per language,
> pause and resume, and streamed answers work on Android and iOS.

<p align="center">
  <img src="https://raw.githubusercontent.com/MuhammadSaqibHanif/ai_read_along/main/screenshots/readme_demo.png" width="320" alt="ai_read_along demo: a Markdown answer, the clean text and a highlighted Arabic word">
</p>

## Why this package

AI answers arrive as Markdown, often mixed with other languages (for example English and Arabic).
A text-to-speech voice would read symbols like "star star" and use one voice for everything.
`ai_read_along` prepares the text first, so the voice can read it well:

1. **Clean** the Markdown symbols.
2. **Split** the text into sentences and pauses.
3. **Tag** each piece with its writing system (Latin, Arabic, ...), so each piece can get its own voice.

## What works now

| Class | What it does |
|---|---|
| `TextCleaner` | Removes Markdown symbols (headers, bullets, bold, links, code fences) |
| `TextSplitter` | Splits text into words and pauses |
| `ScriptDetector` | Finds the writing system of a character |
| `Segmenter` | Combines the steps above into a list of `SpeechPart` |
| `Segmenter.segmentAsync` | The same, in a background isolate (for long text) |
| `AiReadAlong` | `speak`, `stop`, `speakParts`, `speakStream`, `pause`, `resume`, `wordRanges`, `partRanges`, `parts`, `partsChanged`, `done` |
| `SentenceBuffer` | Collects text pieces and returns each complete sentence |
| `VoiceMap` | Chooses the voice language for each writing system |
| `SpeechPart` | `Words` (text and script) or `Pause` (duration) |

## Speak and highlight

```dart
final readAlong = AiReadAlong();

// Create AiReadAlong after the app has started (for example in initState),
// not as a top-level variable before runApp.

readAlong.wordRanges.listen((range) {
  // range.start and range.end are positions in the text you passed to speak().
  setState(() => highlight = range);
});

await readAlong.speak(
  const TextCleaner().clean('Hello **world**!'),
  languageTag: 'en-US',
);

await readAlong.stop();
```

- Android uses `TextToSpeech`, iOS uses `AVSpeechSynthesizer`.
- `wordRanges` sends `(start, end)` for each spoken word. `done` fires when speech ends.
- The same Dart code works on both phones (the bridge is generated with Pigeon).
- Not supported on Flutter Web.

## A voice per language

An AI answer often mixes languages. `speakParts` reads each part with the
voice of its writing system (for example English, then Arabic).

```dart
final readAlong = AiReadAlong();

final clean = const TextCleaner().clean(answer);
final parts = await const Segmenter().segmentAsync(clean);

// partRanges tells you which part and which word is spoken now.
readAlong.partRanges.listen((r) {
  setState(() {
    activePart = r.part;
    start = r.start;
    end = r.end;
  });
});

await readAlong.speakParts(parts);
```

Change the voice languages with `VoiceMap`:

```dart
await readAlong.speakParts(
  parts,
  voiceMap: const VoiceMap(latin: 'en-GB', arabic: 'ar-EG'),
);
```

The phone must have a voice for the language. Install it in the phone's
text-to-speech settings.

## Pause and resume

```dart
await readAlong.speakParts(parts);

await readAlong.pause();   // the voice stops, the highlight stays on the word
await readAlong.resume();  // continues from the start of that word
await readAlong.stop();    // stops for good, the highlight is cleared
```

- `isPaused` tells you which button to show.
- `pause()` does nothing when nothing is speaking.
- `stop()` after `pause()` cannot be resumed.

## Streamed answers

An AI sends its answer in small pieces. `speakStream` speaks each sentence as
soon as it is complete, while the next pieces are still arriving.

```dart
final readAlong = AiReadAlong();

// A new sentence is complete: read `parts` again to draw it.
readAlong.partsChanged.listen((_) {
  setState(() => parts = readAlong.parts);
});

// partRanges tells you which part and which word is spoken now.
readAlong.partRanges.listen((r) {
  setState(() {
    activePart = r.part;
    start = r.start;
    end = r.end;
  });
});

// chunks is a Stream<String>, for example the text of an AI answer.
await readAlong.speakStream(chunks);
```

- The text is cleaned and cut into parts for you, one sentence at a time.
- `speakStream` completes when the stream has ended and everything is spoken.
- `pause()` keeps collecting new text, and `resume()` continues.
- `stop()` ends the stream at once, even when no new text arrives.
- Use `SentenceBuffer` alone if you only need complete sentences.

## Install

```yaml
dependencies:
  ai_read_along: ^0.4.0
```

## Example

```dart
import 'package:ai_read_along/ai_read_along.dart';

void main() {
  const cleaner = TextCleaner();
  const segmenter = Segmenter();

  final clean = cleaner.clean('Say **hello** مرحبا now.');
  final parts = segmenter.segment(clean);

  for (final part in parts) {
    switch (part) {
      case Words(:final text, :final script):
        print('${script.name}: $text');
      case Pause(:final duration):
        print('pause ${duration.inMilliseconds} ms');
    }
  }
}
```

Output:

```
latin: Say hello
arabic: مرحبا
latin: now.
```

For long text, use the async version so the screen stays smooth:

```dart
final parts = await segmenter.segmentAsync(longText);
```

`segmentAsync` uses `Isolate.run`, so it is not supported on Flutter Web.

## Roadmap

- [x] Markdown cleaner, text splitter, script-aware segmenter
- [x] Android voice (Kotlin `TextToSpeech`) with word events
- [x] iOS voice (Swift `AVSpeechSynthesizer`) with word events
- [x] Voice per language part (`speakParts` and `VoiceMap`)
- [x] Pause and resume
- [x] Streamed answers (`speakStream`)
- [ ] Example app with Clean Architecture and BLoC

## License

MIT, see [LICENSE](LICENSE).