# ai_read_along example

## The first screen

It reads a Markdown answer aloud and highlights each word.

- **Speak** reads the text in the box.
- **Stream** sends the same text word by word, like an AI answer.
- The **play bar** has play, pause, next and previous sentence, and speed.
- **Stop** ends the reading.
- **Voice** (top right) lets you choose another English voice.
- **Read Arabic aloud**: turn it off to show the Arabic text without reading it.
- Tap any word to read from there.
- Scroll away from the spoken word, and the play bar shows a button to go back.
- If the phone has no voice for your text, a dialog helps you to get one.

The code is in `lib/main.dart`.

## AI chat

Press **AI chat** (top right). The voice reads each answer while it arrives. The code
is in `lib/chat`, with [BLoC](https://pub.dev/packages/flutter_bloc):

| File | What it does |
|---|---|
| `ai_service.dart` | Where the answers come from. Here it is a pretend AI, so you need no key |
| `chat_bloc.dart` | Gives each piece of the answer to the screen and to the voice |
| `chat_page.dart` | The messages, the play bar and the text field |

To use a real AI, write your own `AiService` that calls your server, and give it to
the `ChatBloc`. The tests are in `test/chat_test.dart`.

## Run it

Use `flutter run` on an Android phone, an iPhone or a simulator.
