# ai_read_along

[![pub package](https://img.shields.io/pub/v/ai_read_along.svg)](https://pub.dev/packages/ai_read_along)
[![CI](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml/badge.svg)](https://github.com/MuhammadSaqibHanif/ai_read_along/actions/workflows/ci.yml)

Text to speech that highlights every word while it speaks, with a ready text widget
and play bar.
It reads normal text, Markdown, HTML, and AI answers that are still arriving.

```dart
ReadAlongText(readAlong: readAlong, markdown: text) // shows the text

ReadAlongPlayBar( // play, pause, next and previous sentence, speed
  readAlong: readAlong,
  onPlay: () => readAlong.speakMarkdown(text),
)
```

<p align="center">
  <img src="https://raw.githubusercontent.com/MuhammadSaqibHanif/ai_read_along/main/screenshots/demo.gif" width="372" alt="An AI answer arrives, and the voice highlights every word while it reads">
  <img src="https://raw.githubusercontent.com/MuhammadSaqibHanif/ai_read_along/main/screenshots/languages.gif" width="260" alt="The voice says hello in English, Chinese, Hindi, Spanish, Arabic, French, Portuguese, Russian, Urdu and German">
</p>

First: an AI answer, read while it arrives. Second: ten languages on an Android phone, each
with its own voice (the waiting time between the voices is cut out).

- **A ready widget:** it highlights the word and the sentence, scrolls with the
  voice, and starts to read from the word that the user taps.
- **Streamed AI answers:** each sentence is spoken as soon as it is complete.
- **Bold, headings, lists and code** look right on the screen, from Markdown and HTML.
- **Clean speech:** Markdown symbols, tables and long web addresses are cleaned, so
  nobody hears "star star".
- **A voice per language:** English, Arabic, Hindi or Chinese in one text get their own
  voices. It knows 17 writing systems.
- **Special words:** you decide how the voice says "SQL" or ﷺ.
- **Speed, pitch, volume and choice of voice:** change them while the voice reads.
- **Pause and resume:** the voice continues from the same word, also after a phone call.
- **Good with other sound:** music pauses while the voice reads, and plays again after.
- **Help for missing voices:** a ready dialog helps the user to download one.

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

## Quick start

```dart
class ReadingPage extends StatefulWidget {
  const ReadingPage({super.key, required this.text});

  final String text; // normal text or Markdown

  @override
  State<ReadingPage> createState() => _ReadingPageState();
}

class _ReadingPageState extends State<ReadingPage> {
  final readAlong = AiReadAlong();
  final textController = ReadAlongTextController();

  @override
  void dispose() {
    readAlong.dispose(); // stops the voice
    textController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: ReadAlongText(
          readAlong: readAlong,
          controller: textController,
          markdown: widget.text,
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: ReadAlongPlayBar(
          readAlong: readAlong,
          textController: textController,
          onPlay: () => readAlong.speakMarkdown(widget.text),
        ),
      ),
    );
  }
}
```

Put `ReadAlongText` in a scroll view. If the user scrolls away, it waits until
the spoken word is on the screen again. With the `textController`, the play bar then
shows a button that goes back to the word. Arabic, Urdu and Hebrew paragraphs are
shown from right to left.

The widget shows bold and italic text, headings, lists and code. The `**` signs are
not shown and not read. A link becomes its text, a long web address becomes the name
of the site, and a table row becomes one line. Emojis are shown, but not read.

You can change the look, or turn parts off:

```dart
ReadAlongText(
  readAlong: readAlong,
  markdown: text,
  style: const TextStyle(fontSize: 20),
  wordStyle: const TextStyle(backgroundColor: Colors.lightGreenAccent),
  sentenceStyle: const TextStyle(), // no sentence highlight
  formatStyles: const {
    TextFormat.heading1: TextStyle(color: Colors.teal),
  },
  autoScroll: false,
  tapToRead: false,
)
```

With `showFormats: false`, all text looks the same.

The [example app](https://github.com/MuhammadSaqibHanif/ai_read_along/blob/main/example/lib/main.dart)
shows everything on one page.

## Read an AI answer while it arrives

Leave `markdown` out. The widget then shows what the voice reads, and new
sentences appear while they arrive.

```dart
ReadAlongText(readAlong: readAlong)

// chunks is a Stream<String>, for example the text of an AI answer.
await readAlong.speakStream(chunks);
```

`pause()` keeps collecting new text, and `stop()` ends the stream at once. If the voice
fails, for example because it is not on the phone, you get the error at once, and the
rest of the answer still arrives on the screen.

The [AI chat example](https://github.com/MuhammadSaqibHanif/ai_read_along/tree/main/example/lib/chat)
is a small chat page with BLoC. It reads each answer while it arrives, and it has
its own tests.

## Read an HTML page

```dart
final page = AiReadAlong.partsOfHtml(
  html,
  hide: 'nav, .advert',   // not on the screen, and not read
  silent: '.quran-verse', // on the screen, but not read
);

ReadAlongText(readAlong: readAlong, parts: page)

readAlong.speakParts(page);
```

`hide` and `silent` are CSS selectors. Leave them out to read the full page. Scripts,
buttons, hidden elements and the small numbers of footnotes are never in the text.
Pictures become their `alt` text.

Do this one time for a page, for example in `initState`, and not in every `build`.
The widget shows the text, not the design of the page: no colors, pictures or links.

## Control the voice

`ReadAlongPlayBar` has a button for most of this. You can also do it yourself:

```dart
await readAlong.pause();  // the highlight stays on the word
readAlong.resume();       // continues from the start of that word
await readAlong.stop();   // ends the reading

readAlong.speed = 1.5;    // from 0.5 to 2.0, also while it reads
readAlong.nextSentence();
readAlong.previousSentence(); // or starts this sentence again
readAlong.speakFrom(3);   // jumps to part 3 of readAlong.parts
```

`state` tells you what the voice does now: idle, preparing, speaking, paused,
completed or failed. For example, for your own play button:

```dart
ValueListenableBuilder(
  valueListenable: readAlong.state,
  builder: (context, state, _) => IconButton(
    icon: Icon(state.isReading ? Icons.pause : Icons.play_arrow),
    onPressed: state.isReading
        ? readAlong.pause
        : state == ReadAlongState.paused
            ? readAlong.resume
            : () => readAlong.speakMarkdown(text),
  ),
)
```

iPhones have their own scale for the speed. The package uses measured values, so
1.5 is close to 1.5 times faster on both systems. The real speed depends on the
voice, and an iPhone cannot read slower than about 0.6.

`await speakMarkdown(...)` waits until the reading ends. That is after the last word, but
also when somebody pauses, stops or jumps to another place. To do something only after the
last word, listen to `state` and wait for `ReadAlongState.completed`.

## Phone calls, music and the background

When a phone call comes, the voice pauses. After the call it goes on from the same
word. Music and videos of other apps pause while the voice reads, and most of them go
on after it. You can change this:

```dart
// Music gets quieter, but does not pause.
readAlong.audioMode = ReadAlongAudioMode.duckOthers;

// After a phone call, wait until the user presses play.
readAlong.resumeAfterInterruption = false;

// Pause when the user leaves the app or locks the phone.
readAlong.whenInBackground = ReadAlongBackground.pause;
```

**Does your app have its own audio player?** Then use `ReadAlongAudioMode.manual`. The
package never changes the sound settings of your app, and your app decides who plays.
On Android, your app must then also pause the voice for a phone call.

By default the package does nothing when the app goes to the background. To read on
there, iOS needs the background mode "Audio", and Android 17 needs a foreground service
in your app.

## Choose a voice

```dart
final voices = await readAlong.voices(language: 'en');
final offline = voices.where((v) => v.isInstalled && !v.needsInternet);
readAlong.setVoice('en-US', offline.first.id);

readAlong.pitch = 1.2;    // from 0.5 (low) to 2.0 (high)
readAlong.volume = 0.5;   // from 0.0 to 1.0
```

You can change all of them while the voice reads. The package does not save them, so
save the `id` in your app if the user should keep the voice.

### Male or female

```dart
readAlong.voiceGender = VoiceGender.male;
```

This works for all languages of a text. If the phone has no such voice for a language, the
phone chooses one. Apple tells apps if a voice is male or female. Android does not, so there
the package knows it only for the voices of Google that we have listened to: Arabic, Urdu
and American English. If a country has no such voice, the voice comes from another country:
the male Urdu voice of Google is from India.

If the gender is important for your app, check it before you read. You can also let the user
listen and choose a voice for `setVoice`, which always wins:

```dart
final arabic = await readAlong.voices(language: 'ar');
final hasMan = arabic.any((v) => v.isInstalled && v.gender == VoiceGender.male);
```

## Words that the voice says in another way

Some signs and short words sound wrong, or the voice skips them. Tell the voice what
to say. The screen still shows the text as it is, and the highlight stays on it.

```dart
readAlong.sayAs = const [
  SayAs('SQL', 'sequel', language: 'en'),
  SayAs('mg', 'milligrams', language: 'en'),
  SayAs('ﷺ', 'peace be upon him', language: 'en'),
  SayAs('ﷺ', 'صلى الله عليه وسلم', language: 'ar'),
];
```

Only full words are changed, so "mg" does not change "img". The list is empty until
you fill it.

## Mixed languages

Every part of a text gets the voice for its writing system: Latin, Arabic, Cyrillic,
Greek, Hebrew, Devanagari (Hindi), Bengali, Gurmukhi (Punjabi), Gujarati, Tamil,
Telugu, Kannada, Malayalam, Thai, Chinese, Japanese and Korean.

The package looks at the letters, not at the language. So French text gets the
English voice until you choose another one with a `VoiceMap`:

```dart
readAlong.speakMarkdown(
  text,
  voiceMap: const VoiceMap(latin: 'fr-FR', chinese: 'zh-TW'),
);
```

Hindi or Urdu in English letters ("kal milte hain, meeting at 5") also gets the English
voice. Try the Hindi voice: `VoiceMap(latin: 'hi-IN')`. On my Android phone it was good for
Roman Hindi, Roman Urdu and a mix with English, and the `ur-PK` voice was not. All Latin
text then gets the Hindi voice, English sentences too.

The voice can also skip a writing system. The text is still shown. For example, a
phone voice should not read Quran verses (for HTML, see also `silent` above):

```dart
const VoiceMap(skip: {Script.arabic})
```

If the phone has no voice for one part, reading stops with a `SpeechException`. For
AI answers it is often better to go on with the next part:

```dart
const VoiceMap(skipMissingVoices: true)
```

Urdu and Arabic use the same letters. If your text is Urdu, use
`VoiceMap(arabic: 'ur-PK')`. If one page has both, make the parts yourself and give
the Urdu parts their own language. They are always read:

```dart
final parts = [
  const Words('یہ اردو ہے۔', Script.arabic, 'ur-PK'),
  const Words('هذه عربية', Script.arabic),
];

ReadAlongText(readAlong: readAlong, parts: parts)

readAlong.speakParts(parts);
```

The [page with 10 languages](https://github.com/MuhammadSaqibHanif/ai_read_along/blob/main/example/lib/languages_page.dart)
in the example app works like this.

If you use a `VoiceMap`, give it to `ReadAlongText` too. It needs the map when a
tap starts the reading.

## Draw the text yourself

You do not have to use the widget. Listen to the reader and draw what you want:

```dart
readAlong.wordRanges.listen((range) {
  // The word is text.substring(range.start, range.end).
  setState(() => highlight = range);
});
readAlong.done.listen((_) {
  setState(() => highlight = null);
});

await readAlong.speak(text, languageTag: 'en-US');
```

For a text with more parts, use `partRanges`, `partStarts`, `parts` and
`partsChanged`.

## When a voice is missing

Not every phone has every voice. The package has a ready dialog for this. On Android
it opens the download screen and closes by itself when the voice is ready. On an
iPhone it tells the user where to look.

```dart
try {
  await readAlong.speakMarkdown(text);
} on SpeechException catch (e) {
  if (e.isVoiceMissing && context.mounted) {
    final isReady = await showMissingVoiceDialog(
      context,
      readAlong: readAlong,
      languageTag: e.languageTag!,
    );
    // If isReady is true, you can read again.
  }
  // e.error and e.message have the details.
}
```

Change the words with `texts: MissingVoiceTexts(...)`, for example for another
language. To make your own dialog, use `voiceStatus` and `openVoiceDownload`.

You can also ask before you read:

```dart
switch (await readAlong.voiceStatus('ur-PK')) {
  case VoiceStatus.ready:
    // The voice is on the phone.
  case VoiceStatus.needsDownload:
    // Android: the user must download it. Some phones can already read online.
  case VoiceStatus.notSupported:
    // The phone has no voice for this language.
}

// Bosnian and Croatian are close, so try both. Null means: none is ready.
final tag = await readAlong.firstReadyLanguage(['bs-BA', 'hr-HR']);
```

If the download screen does not open, the user can find it:

* **Android:** search for "text-to-speech" in the phone settings.
* **iPhone:** Settings > Accessibility > Read & Speak > Voices. Before iOS 26 it is
  called Spoken Content.

## What does not work everywhere

| Where | What to know |
|---|---|
| Android 5, 6 and 7 | The phone does not report single words. The sentence is highlighted, and `resume` starts at the beginning of the sentence |
| Some Android voices | They do not report words either. Then you see the same as on Android 7 |
| Changing the language | The phone loads the next voice first. On our Android test phone this took 1 to 4 seconds for each new language |
| iPhone | An app cannot open the voice download screen, so the dialog shows the steps |
| iPhone with Xcode 27 | Xcode 27 needs an app for iOS 15 or newer. Flutter 3.47 changes this in your project |
| Sound with the screen off | Your app needs a background mode, see [above](#phone-calls-music-and-the-background). There are no buttons on the lock screen |
| Markdown | HTML tags and math formulas inside Markdown are shown and read as they are |
| Audio files | The voice cannot be saved to a file |
| Web and desktop | Not supported yet |

The package was tested on a real Android phone and on the iPhone simulator. The test on a
real iPhone, with a real phone call, is still open. If something does not work on your
phone, please open an [issue](https://github.com/MuhammadSaqibHanif/ai_read_along/issues).

## Coming from flutter_tts

[flutter_tts](https://pub.dev/packages/flutter_tts) is a good choice when you need only
the voice, a web or desktop app, or audio files. Use `ai_read_along` when the user also
reads the text on the screen. Both use the voices of the phone, so they sound the same.

| flutter_tts | ai_read_along |
|---|---|
| `setLanguage('en-US')`, then `speak(text)` | `speak(text, languageTag: 'en-US')` |
| `awaitSpeakCompletion(true)` | Not needed, `await speak(...)` waits for the end |
| `pause()`, then `speak(text)` again | `pause()`, then `resume()` |
| `setSpeechRate(0.5)` is the normal speed | `speed = 1.0` is the normal speed |
| `setPitch(1.2)`, `setVolume(0.8)` | `pitch = 1.2`, `volume = 0.8` |
| `getVoices`, `setVoice({...})` | `voices()`, `setVoice('en-US', id)` |
| `isLanguageInstalled('en-US')` | `voiceStatus('en-US')` |
| `setProgressHandler(...)` | `ReadAlongText`, or `wordRanges` |
| `setStartHandler`, `setCompletionHandler` and so on | `state` |
| `setErrorHandler(...)` | A `SpeechException` that you can catch |
| `setIosAudioCategory(...)`, `speak(text, focus: true)` | `audioMode` |

The place of a word always belongs to your full text, also after a pause, after a change
of the speed, and in a very long text. With `flutter_tts` on Android, the places start
again from 0 after a pause, and your app has to add the difference.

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
- [x] A ready widget: highlight, auto-scroll and tap a word to start
- [x] Speed, pitch, volume and choice of voice
- [x] 17 writing systems
- [x] Help the user to download a missing voice
- [x] Pause when a phone call comes, and work well with other sound
- [x] Jump to the next or previous sentence, and a ready play bar
- [x] Read HTML, and keep bold text and headings on the screen
- [x] Words that the voice says in another way
- [x] An AI chat example with BLoC
- [x] Version 1.0.0
- [ ] Tests on a real iPhone

Do you need something else? Please open an
[issue](https://github.com/MuhammadSaqibHanif/ai_read_along/issues).

Do you want to know how it works inside, and why? Read
[DESIGN.md](https://github.com/MuhammadSaqibHanif/ai_read_along/blob/main/DESIGN.md).

## License

MIT, see [LICENSE](LICENSE).
