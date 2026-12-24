// One emoji can have many parts: a flag has 2, a family has up to 7.
// The signs ©, ® and ™ are emojis for Unicode, but we want to read them.
const _one = r'(?![©®™])'
    r'[\p{Extended_Pictographic}\p{Emoji_Presentation}\u{E0020}-\u{E007F}]';
final _emoji = RegExp('$_one(?:[\\uFE0F\\u200D]|$_one)*', unicode: true);

/// Replaces every emoji in [text] with spaces, so the voice does not read it.
///
/// The result has the same length, so word positions stay correct. This is
/// important on Android: some voices count an emoji as 1 letter, but Dart
/// counts 2 or more. Then every word after the emoji had a wrong position.
String hideEmojis(String text) =>
    text.replaceAllMapped(_emoji, (m) => ' ' * m[0]!.length);
