/// Tells the voice to say something else than the text on the screen.
///
/// ```dart
/// const SayAs('ﷺ', 'peace be upon him', language: 'en')
/// const SayAs('SQL', 'sequel')
/// ```
///
/// Give it to `AiReadAlong.sayAs`.
class SayAs {
  /// Creates a rule: the voice says [spoken] for every [text].
  const SayAs(this.text, this.spoken, {this.language});

  /// The text on the screen. Big and small letters are different.
  ///
  /// It must be a full word: `SQL` does not change "MySQL". It can also be a
  /// sign, an emoji or more words.
  final String text;

  /// What the voice says. With an empty text, the voice says nothing.
  final String spoken;

  /// Only for voices in this language: `en` is every English voice, and
  /// `en-GB` is only the British one. Null means: every voice.
  final String? language;

  @override
  bool operator ==(Object other) =>
      other is SayAs &&
      other.text == text &&
      other.spoken == spoken &&
      other.language == language;

  @override
  int get hashCode => Object.hash(text, spoken, language);
}
