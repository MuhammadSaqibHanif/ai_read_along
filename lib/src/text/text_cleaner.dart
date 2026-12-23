/// Removes Markdown symbols, so the voice reads only words
/// (not "star star" or "hash").
class TextCleaner {
  /// Creates a cleaner.
  const TextCleaner();

  /// Returns [input] without Markdown symbols.
  String clean(String input) {
    var text = input;
    // 1. Code fences ``` : remove the fence, keep the code.
    text = text.replaceAll(RegExp(r'```[a-zA-Z]*\n?'), '');
    // 2. Headers "# Title" -> "Title"
    text = text.replaceAll(RegExp(r'^[ \t]*#{1,6}[ \t]+', multiLine: true), '');
    // 3. List bullets "- item" or "* item" -> "item"
    text = text.replaceAll(RegExp(r'^[ \t]*[-*+][ \t]+', multiLine: true), '');
    // 4. Links "[label](url)" -> "label"
    text = text.replaceAllMapped(
      RegExp(r'\[([^\]]+)\]\([^)]+\)'),
      (m) => m[1]!,
    );
    // 5. Bold, italic, inline code: ** __ * `
    text = text.replaceAll(RegExp(r'\*\*|__|\*|`'), '');
    // 6. Many spaces -> one space
    text = text.replaceAll(RegExp(r'[ \t]+'), ' ');
    return text.trim();
  }
}
