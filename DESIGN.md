# How ai_read_along works inside

This page is for people who want to change the package, or who want to know why it is
built like this. To use the package, read the [README](README.md).

## The goal

The user reads a text on the screen while the phone reads it aloud. The highlight must
always be on the word that the voice says, also when:

- the text is an AI answer that is still arriving,
- one sentence has two languages, for example English and Arabic,
- the text has Markdown or HTML in it,
- the user pauses, changes the speed, or gets a phone call.

Not a goal: our own voices, a server, or audio files. The package uses the voices of the
phone, so it is free, needs no key, and works offline when the voice is on the phone.

## The big picture

```
 Markdown, HTML or a stream of text pieces
                  |
                  v
   Text tools (only Dart)          clean, cut into sentences,
                  |                find the writing system
                  v
   List of parts: Words, Pause, Words ...
          |                  |
          v                  v
   AiReadAlong          ReadAlongText (widget)
   (the play loop)      draws the parts and the highlight
          |                  ^
          |                  |  "part 3, letters 10 to 15"
          v                  |
   Pigeon messages  ---------+
          |
          v
   Kotlin: TextToSpeech      Swift: AVSpeechSynthesizer
```

| Layer | Its job | Where |
|---|---|---|
| Text tools | Turn any text into parts | `lib/src/text/` |
| Player | Read the parts one by one, pause, resume, jump | `lib/ai_read_along.dart` |
| Widgets | Show the text, the highlight and the buttons | `lib/src/widget/` |
| Phone code | Speak one short text and report its words | `android/`, `ios/` |

**The phone code is small on purpose.** It speaks one text and reports words. It does not
know about sentences, Markdown or streams. All of that is Dart, so it is written once,
works the same on both systems, and can be tested without a phone.

## What happens with one AI answer

1. The app gives a `Stream<String>` to `speakStream`.
2. `SentenceBuffer` collects the pieces until a sentence is complete.
3. `MarkdownCleaner` removes the signs and remembers what was bold or a heading.
4. `Segmenter` cuts the sentence where the writing system changes.
5. The new parts go to the end of the list. The widget draws them.
6. The play loop takes the next part and sends it to the phone with the right voice. If
   there is no next part yet, it waits.
7. The phone reports each word. The player turns this into a place in the part, and the
   widget moves the highlight.

Steps 1 to 5 and steps 6 to 7 run side by side. So the first sentence is already spoken
while the AI still writes the third one.

## The decisions

### 1. Speak sentences, not pieces and not the full answer

An AI sends pieces like `Hello wor` and `ld. How a`. Reading each piece sounds broken.
Waiting for the full answer means many seconds of silence. A sentence is the smallest
text that sounds natural.

**The price:** we must know where a sentence ends. `3.14`, `Dr. Ali` and `1.` in a list
have a dot too. And at the end of a piece, `3.` can still become `3.14`. So a mark at the
very end waits until the next piece arrives.

### 2. Each writing system is its own part

An English voice cannot read Arabic. So `Segmenter` cuts "You can say مرحبا now" into
three parts, and each one gets its own voice.

We look at the **letters**, not at the language. That is fast, always gives the same
answer, and works for one single word.

**The price:** English and French have the same letters, and so do Arabic and Urdu. The
app must say which one it is, with a `VoiceMap`.

### 3. Every request has a number

The phone answers late. After a jump to another sentence, one more word event of the old
text can arrive, and it would move the new highlight. So each request gets a new number,
and each event brings it back. An event with an old number is ignored.

The play loop uses the same idea: a new loop gets a new number, and an old loop that wakes
up late sees it and ends. So only one loop can change the state.

### 4. Pause is our own, not the one of the phone

Android's `TextToSpeech` has no pause, only stop. So `pause()` stops the voice and
remembers the word, and `resume()` speaks the rest of the text from that word. iOS has a
pause, but we do not use it, so both systems behave the same.

This also gives us other things almost for free: a new speed while it reads, "next
sentence", a tap on a word, and going on after a phone call. All of them are "start again
from this place".

**The price:** after a pause the voice says the current word again from its start.

### 5. The voice text and the screen text can be different

The voice does not say emojis, and with `sayAs` it says "peace be upon him" for ﷺ. Then
the places that the phone reports do not fit the text on the screen. `SpokenText`
remembers which piece belongs to which place, and brings every place back.

Emojis taught us this. Dart counts most emojis as 2 letters, but the voice of one test
phone counted 1. After an emoji, the highlight was on the wrong letters. Now the voice gets
spaces in the place of an emoji, with the same length, so all sides count the same.

### 6. Only the line with the spoken word is built again

A long text gets several word events in a second. Building all of it for each word is slow.
So the text is cut into lines (paragraphs and list items), and each line listens to the
position by itself. A line that has no highlight before and after does nothing.

### 7. Slow work must not stop the screen

On an iPhone, the first text can need seconds, because iOS loads the voice. In a recording
of the simulator, the screen stood still for 2.9 seconds. Now the slow Swift work runs on
its own queue, one job after another. The start of the voice then stopped the app for 20 ms
or less (measured with `freeze_test.dart` on the simulator).

**The price:** answers and events come from another thread, so they must go back to the main
thread before they go to Dart.

### 8. Measure the speed

Speed 1.5 must mean "1.5 times faster". Android has such a number. iOS has its own numbers from 0
to 1, and Apple does not explain them. The first simple formula was wrong: speed 2 was
really about 4. So we measured the real times with `speed_test.dart` and put them into a
small table.

**The price:** the table comes from one English voice, so other voices can be a little
different.

### 9. Pigeon for the messages

The package sends messages between Dart, Kotlin and Swift. With a normal `MethodChannel`,
names and types are plain text, and a mistake shows up only when the app runs. Pigeon makes
the code for all three languages from one file, `pigeons/messages.dart`, so the compiler
finds the mistake.

**The price:** after a change in this file, the code must be made again.

### 10. No Material in the package

The widgets use only the basic part of Flutter. So they work with every design, and they do
not break when Material changes. This means a little more code for the dialog and the play
bar. The highlight color is chosen from the color of the text: light text means a dark page.

## When something goes wrong

- The phone cannot speak: the app gets a `SpeechException` with a clear reason, for example
  `voiceNotInstalled`. The voice must not stay silent without a reason.
- A voice is missing: `showMissingVoiceDialog` helps the user, or `skipMissingVoices` goes
  on with the next part.
- A phone call: the reading pauses, and goes on from the same word after the call.
- The AI stream hangs: `stop()` ends at once and does not wait for the stream.
- Two readers at the same time: the phone has one voice, so the new reader wins and the old
  one stops.

## How it is tested

- **Tests without a phone:** a fake phone (`test/fake_host.dart`) answers the player, so
  pauses, jumps, late events and errors are tested in seconds.
- **GitHub, after each push:** the tests run on the oldest and the newest Flutter that we
  support, and the Android and iOS apps are built.
- **On a phone or simulator:** `example/integration_test/` measures the speed and looks for
  freezes. GitHub does not run these, because they need a real voice.

## Limits, and what could come next

- **The text is cleaned on the main thread.** This is fine for an AI answer. For a very long
  text, `Segmenter.segmentAsync` works in another isolate, but it needs clean text.
- **All parts stay in memory, and all lines are built.** For a full book, show one chapter
  at a time.
- **No word events on Android 7 and older.** There, the sentence is highlighted.
- **Sentence rules are written by hand.** They are small and fast, but a rare short word
  with a dot can still cut a sentence too early.
