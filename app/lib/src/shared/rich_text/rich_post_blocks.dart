
enum InlineKind { text, bold, italic, strike, code, link, image, mention }

class InlineToken {
  const InlineToken(this.kind, this.text, {this.href});
  final InlineKind kind;
  final String text;
  final String? href;
}

enum BlockKind {
  paragraph,
  heading,
  bulletList,
  orderedList,
  quote,
  callout,
  code,
  divider,
  table,
  chart,
  image,
  video,
  audio,
  card,
  forward,
}

/// The type of a `:::card` directive (user / agent / tool / space).
enum CardKind { user, agent, tool, space }

class PostCard {
  const PostCard(this.kind, this.target);
  final CardKind kind;
  final String target;
}

class PostBlock {
  const PostBlock(this.kind, this.inline,
      {this.level,
      this.code,
      this.language = '',
      this.tone = '',
      this.rows,
      this.cells,
      this.chart,
      this.url,
      this.card,
      this.data});
  final BlockKind kind;

  /// Inline tokens for paragraph/heading/list/quote/callout lines.
  final List<List<InlineToken>> inline;
  final int? level;
  final String? code;

  /// A code block's language, from its fence (```python).
  final String language;

  /// A callout's tone: note, tip, important, warning, caution.
  final String tone;

  /// Table rows as a flat token list (previews). Prefer [cells] to draw.
  final List<List<InlineToken>>? rows;

  /// Table rows, each a list of cells.
  final List<List<List<InlineToken>>>? cells;
  final Map<String, dynamic>? chart;
  final String? url;
  final PostCard? card;

  /// A `:::post` directive's post: its id, its author's account id, name,
  /// handle and picture, and its body.
  final Map<String, dynamic>? data;
}
