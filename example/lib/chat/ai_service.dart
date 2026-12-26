/// Where the answers come from. The chat does not know which AI it is.
abstract interface class AiService {
  /// Sends the answer to [question] piece by piece.
  Stream<String> answer(String question);
}

/// A pretend AI, so the example works without a server and without a key.
///
/// In your app, make your own [AiService] that calls your server. Never put the
/// key of an AI company into the app: other people can take it out.
class FakeAiService implements AiService {
  const FakeAiService();

  static const _answers = {
    'What is Flutter?':
        '## Flutter in short\n\n'
        'Flutter is a toolkit from Google. You write **one** app, and it runs '
        'on Android and iPhone.\n\n'
        '- The language is *Dart*.\n'
        '- Everything on the screen is a widget.\n'
        '- `hot reload` shows your changes at once.\n\n'
        'Would you like a small first example?',
    'How do I say hello in Arabic?':
        '## Hello in Arabic\n\n'
        'You say مرحبا, and it means **hello**. A longer greeting is '
        'السلام عليكم.\n\n'
        '- The voice *changes* for the Arabic words.\n'
        '- Tap any word to read from there.',
    'Give me 3 tips to learn faster':
        'Here are **3 tips** that help most people:\n\n'
        '1. Study for a short time, but every day.\n'
        '2. Explain the topic to a friend in simple words.\n'
        '3. Sleep well, because the brain learns at night too.\n\n'
        'Start with number one today. Fifteen minutes are enough.',
  };

  /// Questions that this pretend AI can answer.
  static List<String> get questions => _answers.keys.toList();

  @override
  Stream<String> answer(String question) async* {
    final text =
        _answers[question] ??
        'I am only a demo, so I know just a few answers. Your question was: '
            '"$question". In a real app, an AI answers here.';
    await Future<void>.delayed(const Duration(milliseconds: 600));
    // Split after every space or new line, so each piece is one word.
    for (final piece in text.split(RegExp(r'(?<=\s)'))) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      yield piece;
    }
  }
}
