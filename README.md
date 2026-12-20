# ai_read_along

[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Speak streamed AI answers with word highlight and a voice per language part.

> **Status: v0.1.0 preview.** Speak and word highlight work on Android and iOS.
> The controller (queue, pause, resume) is coming next.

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

## Install

```yaml
dependencies:
  ai_read_along: ^0.0.1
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
- [ ] Voice per language part (use `Segmenter` parts with different `languageTag`)
- [ ] Example app with Clean Architecture and BLoC

## License

MIT, see [LICENSE](LICENSE).