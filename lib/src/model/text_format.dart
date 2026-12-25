/// How a piece of a Markdown text looks on the screen.
enum TextFormat {
  /// `**bold**`
  bold,

  /// `*italic*`
  italic,

  /// `~~deleted~~`
  strikethrough,

  /// Code: `` `print()` `` or a line of a code block.
  code,

  /// A line of a list: `- item`. The sign itself is not in the text.
  listItem,

  /// `# Heading`
  heading1,

  /// `## Heading`
  heading2,

  /// `### Heading`
  heading3,

  /// `#### Heading`
  heading4,

  /// `##### Heading`
  heading5,

  /// `###### Heading`
  heading6;

  /// True for [heading1] to [heading6].
  bool get isHeading => index >= heading1.index;
}

/// A piece of a text that has a [format]: `text.substring(start, end)`.
typedef FormatRange = ({int start, int end, TextFormat format});
