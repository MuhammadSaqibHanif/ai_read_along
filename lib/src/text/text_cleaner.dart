import 'markdown_cleaner.dart';

/// Removes Markdown symbols, so the voice reads only words
/// (not "star star" or "hash").
class TextCleaner {
  /// Creates a cleaner.
  const TextCleaner();

  /// Returns [input] without Markdown symbols.
  ///
  /// * Links and pictures become their text: `[docs](https://…)` is "docs".
  /// * A web address becomes the name of the site: "dart.dev".
  /// * A table row becomes one line: `| Ali | 5 |` is "Ali, 5".
  /// * Code stays as it is, only the \` signs go away.
  String clean(String input) => MarkdownCleaner().add(input).text;
}
