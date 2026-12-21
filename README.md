# ai_read_along

[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Speak streamed AI answers with word highlight and a voice per language part.

> **Status: v0.2.0 preview.** Speak, word highlight and a voice per language
> work on Android and iOS. The controller (queue, pause, resume) is coming next.

![ai_read_along demo: Markdown answer, clean text and a highlighted Arabic word](https://raw.githubusercontent.com/MuhammadSaqibHanif/ai_read_along/main/screenshots/ios_highlight.png)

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
| `AiReadAlong` | `speak`, `stop`, `speakParts`, `wordRanges`, `partRanges`, `done` |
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

## Install

```yaml
dependencies:
  ai_read_along: ^0.2.0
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
- [ ] `ReadAlongController` for streamed answers (queue, pause, resume, stop)
- [x] Voice per language part (`speakParts` and `VoiceMap`)
- [ ] Example app with Clean Architecture and BLoC

## License

MIT, see [LICENSE](LICENSE).