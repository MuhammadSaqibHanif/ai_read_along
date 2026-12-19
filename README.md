# ai_read_along

[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Speak streamed AI answers with word highlight and a voice per language part.

> **Status: v0.0.1 preview.** The text pipeline works and is tested.
> Native voice for Android and iOS is coming next.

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
- [ ] Android voice (Kotlin `TextToSpeech`) with word events
- [ ] iOS voice (Swift `AVSpeechSynthesizer`) with word events
- [ ] `ReadAlongController` for streamed answers (queue, pause, resume, stop)
- [ ] Example app with Clean Architecture and BLoC

## License

MIT, see [LICENSE](LICENSE).