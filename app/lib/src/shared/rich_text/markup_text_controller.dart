import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import '../../design/tokens/theme_surface.dart';

/// A text field's controller that shows its markdown as it will look: bold
/// runs bold, links tinted, mentions highlighted, with the marks themselves
/// faded, so formatting reads without a preview while staying plain text.
class MarkupTextController extends TextEditingController {
  MarkupTextController({super.text});

  static final _pattern = RegExp(
    r'(\*\*)(.+?)(\*\*)' // bold
    r'|(~~)(.+?)(~~)' // strike
    r'|(`)([^`]+)(`)' // code
    r'|(\[)([^\]]+)(\]\([^)]*\))' // link
    r'|(?<![\w*])(\*)([^*\n]+)(\*)(?!\*)' // italic
    r'|(?<![\w])(_)([^_\n]+)(_)(?![\w])' // italic
    r'|(@[\w.-]+)',
  ); // mention

  @override
  TextSpan buildTextSpan({
    required BuildContext context,
    TextStyle? style,
    required bool withComposing,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final base = style ?? const TextStyle();
    final mark = base.copyWith(color: scheme.outline);
    final source = text;
    if (withComposing && value.isComposingRangeValid) {
      return super.buildTextSpan(
        context: context,
        style: style,
        withComposing: withComposing,
      );
    }
    final spans = <InlineSpan>[];
    var at = 0;
    for (final m in _pattern.allMatches(source)) {
      if (m.start > at) {
        spans.add(TextSpan(text: source.substring(at, m.start)));
      }
      if (m.group(19) != null) {
        spans.add(
          TextSpan(
            text: m.group(19),
            style: base.copyWith(
              color: scheme.primary,
              fontWeight: context.weight(700),
            ),
          ),
        );
      } else {
        // Find which alternative matched: groups come in threes.
        for (var g = 1; g < 19; g += 3) {
          if (m.group(g) == null) continue;
          final inner = switch (g) {
            1 => base.copyWith(fontWeight: context.weight(700)),
            4 => base.copyWith(decoration: TextDecoration.lineThrough),
            7 => base.copyWith(
              fontFamily: 'monospace',
              color: scheme.primary,
              backgroundColor: context.surfaceColor(SurfaceRole.inset),
            ),
            10 => base.copyWith(
              color: scheme.primary,
              decoration: TextDecoration.underline,
              decorationColor: scheme.primary.withValues(alpha: .5),
            ),
            _ => base.copyWith(fontStyle: FontStyle.italic),
          };
          spans
            ..add(TextSpan(text: m.group(g), style: mark))
            ..add(TextSpan(text: m.group(g + 1), style: inner))
            ..add(TextSpan(text: m.group(g + 2), style: mark));
          break;
        }
      }
      at = m.end;
    }
    if (at < source.length) spans.add(TextSpan(text: source.substring(at)));
    return TextSpan(style: base, children: spans);
  }

  /// Wraps the selection in [left] and [right], or unwraps it when it is
  /// already wrapped. With nothing selected, inserts the marks around
  /// [placeholder] and selects it.
  ///
  /// A selection is formatted by whole words, as word processors do: the
  /// spaces at its ends are left out and a word it cuts into is taken whole
  /// (`**` around " th" of "ship this" bolds "this", not " th").
  void toggleWrap(String left, String right, {String placeholder = 'text'}) {
    final t = text;
    var sel = selection;
    if (!sel.isValid) sel = TextSelection.collapsed(offset: t.length);
    final (start, end) = wordSpan(t, sel.start, sel.end);
    // Unwrap a selection whose marks sit just outside it…
    if (start >= left.length &&
        end + right.length <= t.length &&
        t.substring(start - left.length, start) == left &&
        t.substring(end, end + right.length) == right) {
      value = TextEditingValue(
        text:
            t.substring(0, start - left.length) +
            t.substring(start, end) +
            t.substring(end + right.length),
        selection: TextSelection(
          baseOffset: start - left.length,
          extentOffset: end - left.length,
        ),
      );
      return;
    }
    // …or inside it.
    final selected = t.substring(start, end);
    if (selected.length >= left.length + right.length &&
        selected.startsWith(left) &&
        selected.endsWith(right)) {
      final inner = selected.substring(
        left.length,
        selected.length - right.length,
      );
      value = TextEditingValue(
        text: t.substring(0, start) + inner + t.substring(end),
        selection: TextSelection(
          baseOffset: start,
          extentOffset: start + inner.length,
        ),
      );
      return;
    }
    final inner = selected.isEmpty ? placeholder : selected;
    value = TextEditingValue(
      text: t.substring(0, start) + left + inner + right + t.substring(end),
      selection: TextSelection(
        baseOffset: start + left.length,
        extentOffset: start + left.length + inner.length,
      ),
    );
  }

  static final _wordChar = RegExp(r'[\p{L}\p{N}\p{M}_]', unicode: true);

  /// The range [start]–[end] of [text] snapped to whole words: whitespace
  /// at its ends dropped, and widened to the start and end of a word it cuts
  /// into. An empty or all-space range stays where it is.
  static (int, int) wordSpan(String text, int start, int end) {
    if (start >= end) return (start, end);
    var s = start, e = end;
    while (s < e && text[s].trim().isEmpty) {
      s++;
    }
    while (e > s && text[e - 1].trim().isEmpty) {
      e--;
    }
    if (s == e) return (start, end);
    while (s > 0 &&
        _wordChar.hasMatch(text[s - 1]) &&
        _wordChar.hasMatch(text[s])) {
      s--;
    }
    while (e < text.length &&
        _wordChar.hasMatch(text[e]) &&
        _wordChar.hasMatch(text[e - 1])) {
      e++;
    }
    return (s, e);
  }

  /// Replaces the selection with [snippet] and puts the caret after it.
  void insert(String snippet) {
    final t = text;
    var sel = selection;
    if (!sel.isValid) sel = TextSelection.collapsed(offset: t.length);
    value = TextEditingValue(
      text: t.substring(0, sel.start) + snippet + t.substring(sel.end),
      selection: TextSelection.collapsed(offset: sel.start + snippet.length),
    );
  }

  /// The selected text ("" when nothing is selected).
  String get selectedText {
    final sel = selection;
    if (!sel.isValid || sel.isCollapsed) return '';
    return text.substring(sel.start, sel.end);
  }
}
