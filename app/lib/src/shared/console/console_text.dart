import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/capitalized.dart';
import '../../core/utils/context_extensions.dart';
import '../../core/utils/error_text.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/page_tiles.dart';
import '../../design/widgets/row_parts.dart';
import 'console_cards.dart';

/// What stands in a card that has nothing to show, and why.
/// A word of the node as a person reads it: "rolled_back" is "Rolled back".
String wordOf(BuildContext context, Object? word) =>
    context.l10n.dataLoose(capitalized('${word ?? ''}'.replaceAll('_', ' ').trim()));

/// Nothing to list, in the place and on the card of the list.
class ConsoleEmpty extends StatelessWidget {
  const ConsoleEmpty(this.title, this.body, {super.key, this.icon});
  final String title;
  final String body;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => OnCard.of(context) ? _body(context) : ListCard(children: [_body(context)]);

  Widget _body(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: 24, horizontal: 20)),
    child: Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          IconTile(icon ?? AppIcons.inbox, size: 44),
          SizedBox(height: context.space(10)),
          Text(context.l10n.dataLoose(title), textAlign: TextAlign.center, style: AppRow.titleStyle(context)),
          if (body.isNotEmpty)
            Text(context.l10n.dataLoose(body), textAlign: TextAlign.center, style: AppRow.subtitleStyle(context)),
        ],
      ),
    ),
  );
}

/// One fact in a card: its name and its value. What nobody knows is left out.
class ConsoleFact extends StatelessWidget {
  const ConsoleFact(this.label, this.value, {super.key, this.mono = false, this.color});
  final String label;
  final String value;
  final bool mono;
  final Color? color;
  @override
  Widget build(BuildContext context) => value.isEmpty || value == '—'
      ? const SizedBox.shrink()
      : Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 7)),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (color != null) ...[
                Container(
                  margin: context.insetsDirectional(const EdgeInsetsDirectional.only(top: 4, end: 10)),
                  width: 10,
                  height: 10,
                  decoration: ShapeDecoration(color: color, shape: context.style.shapeOf(context.corners(3))),
                ),
              ],
              Expanded(
                child: Text(
                  context.l10n.dataLoose(label),
                  style: TextStyle(fontSize: context.text.label, color: Theme.of(context).colorScheme.onSurfaceVariant),
                ),
              ),
              SizedBox(width: context.space(16)),
              Flexible(
                child: Align(
                  alignment: AlignmentDirectional.centerEnd,
                  // Its own storage key: inside an ExpansionTile the text's
                  // scroll offset would otherwise share the tile's saved state.
                  child: KeyedSubtree(
                    key: PageStorageKey<String>('kv:$label'),
                    child: SelectableText(
                      value,
                      textAlign: TextAlign.end,
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontFamily: mono ? 'monospace' : null,
                        fontWeight: context.weight(600),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        );
}

/// Lays [children] out in equal columns: [maxColumns] on wide screens, fewer
/// as the width shrinks. Key figures ([ConsoleFigure]) stand two beside each
/// other on a phone, all of one height, and fill their last line; anything
/// else takes the whole width there.
class ConsoleGrid extends StatelessWidget {
  const ConsoleGrid({
    super.key,
    required this.children,
    this.maxColumns = 4,
    this.minTileWidth = 220,
    this.spacing = 12,
  });
  final List<Widget> children;
  final int maxColumns;
  final double minTileWidth;
  final double spacing;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final figures = children.every((child) => child is ConsoleFigure);
      final min = figures ? math.min(minTileWidth, 150) : minTileWidth;
      final fit = ((constraints.maxWidth + spacing) / (min + spacing)).floor();
      final count = math.max(1, math.min(children.length, math.min(maxColumns, fit)));
      if (figures) {
        return Column(
          children: [
            for (final (i, line) in children.slices(count).indexed) ...[
              if (i > 0) SizedBox(height: spacing),
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final (i, child) in line.indexed) ...[
                      if (i > 0) SizedBox(width: spacing),
                      Expanded(child: child),
                    ],
                  ],
                ),
              ),
            ],
          ],
        );
      }
      final width = (constraints.maxWidth - spacing * (count - 1)) / count;
      return Wrap(
        spacing: spacing,
        runSpacing: math.max(spacing, 20),
        children: [for (final child in children) SizedBox(width: width, child: child)],
      );
    },
  );
}

String plain(double value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 10000) return '${(value / 1000).toStringAsFixed(1)}K';
  return value == value.roundToDouble() ? value.round().toString() : value.toStringAsFixed(1);
}

/// `Text` for the admin console: runs the string through the loose Persian
/// lookup so composite lines ("125 credits", "1 waiting · bank") and status
/// words are translated, and passes everything else through unchanged.
class ConsoleText extends StatelessWidget {
  const ConsoleText(
    this.data, {
    super.key,
    this.style,
    this.textAlign,
    this.overflow,
    this.maxLines,
    this.softWrap,
    this.semanticsLabel,
    this.textDirection,
  });

  final String data;
  final TextStyle? style;
  final TextAlign? textAlign;
  final TextOverflow? overflow;
  final int? maxLines;
  final bool? softWrap;
  final String? semanticsLabel;
  final TextDirection? textDirection;

  @override
  Widget build(BuildContext context) => Text(
    context.l10n.dataLoose(data),
    style: style,
    textAlign: textAlign,
    overflow: overflow,
    maxLines: maxLines,
    softWrap: softWrap,
    semanticsLabel: semanticsLabel,
    textDirection: textDirection,
  );
}

extension ConsoleFeedback on State {
  /// Says [message] in the person's language, like [ConsoleText] shows it.
  void tell(String message) => say(appL10n.dataLoose(message));

  /// Says why something could not be read. For `ref.listen`.
  void tellFailure(Object? _, AsyncValue<Object?> read) {
    if (read.hasError && !read.isLoading) tell(errorText(read.error!));
  }
}
