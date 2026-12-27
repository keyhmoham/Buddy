import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';

class AdminEmptyState extends StatelessWidget {
  const AdminEmptyState(this.title, this.body, {super.key, this.icon});
  final String title;
  final String body;
  final IconData? icon;
  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 32, horizontal: 20)),
      child: Center(
        child: Column(children: [
          Container(
            width: 64,
            height: 64,
            decoration: ShapeDecoration(
                color: ThemeRoles.wellFill(context),
                shape: context.style.shape(context.corner(28))),
            child: Icon(icon ?? AppIcons.inbox,
                size: context.iconSize(30), color: ThemeRoles.wellInk(context)),
          ),
          SizedBox(height: context.space(14)),
          Text(context.l10n.dataLoose(title),
              style:
                  TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700))),
          SizedBox(height: context.space(4)),
          Text(context.l10n.dataLoose(body),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant)),
        ]),
      ),
    );
  }
}

class AdminKeyValue extends StatelessWidget {
  const AdminKeyValue(this.label, this.value,
      {super.key, this.mono = false, this.color});
  final String label;
  final String value;
  final bool mono;
  final Color? color;
  @override
  Widget build(BuildContext context) => Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 7)),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          if (color != null) ...[
            Container(
                margin: context.insetsDirectional(const EdgeInsetsDirectional.only(top: 4, end: 10)),
                width: 10,
                height: 10,
                decoration: ShapeDecoration(
                    color: color, shape: context.style.shapeOf(context.corners(3)))),
          ],
          Expanded(
              child: Text(context.l10n.dataLoose(label),
                  style: TextStyle(
                      fontSize: context.text.label,
                      color: Theme.of(context).colorScheme.onSurfaceVariant))),
          SizedBox(width: context.space(16)),
          Flexible(
            child: Align(
              alignment: AlignmentDirectional.centerEnd,
              // Its own storage key: inside an ExpansionTile the text's
              // scroll offset would otherwise share the tile's saved state.
              child: KeyedSubtree(
                key: PageStorageKey<String>('kv:$label'),
                child: SelectableText(value.isEmpty ? '—' : value,
                    textAlign: TextAlign.end,
                    style: TextStyle(
                        fontSize: context.text.label,
                        fontFamily: mono ? 'monospace' : null,
                        fontWeight: context.weight(600))),
              ),
            ),
          ),
        ]),
      );
}

/// Lays [children] out in equal columns: [maxColumns] on wide screens, fewer
/// as the width shrinks, one per row on a phone.
class AdminGrid extends StatelessWidget {
  const AdminGrid({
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
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final fit =
            ((constraints.maxWidth + spacing) / (minTileWidth + spacing))
                .floor();
        final count =
            math.max(1, math.min(children.length, math.min(maxColumns, fit)));
        final width = (constraints.maxWidth - spacing * (count - 1)) / count;
        return Wrap(spacing: spacing, runSpacing: spacing, children: [
          for (final child in children) SizedBox(width: width, child: child)
        ]);
      });
}

String plain(double value) {
  if (value >= 1000000) return '${(value / 1000000).toStringAsFixed(1)}M';
  if (value >= 10000) return '${(value / 1000).toStringAsFixed(1)}K';
  return value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(1);
}

/// `Text` for the admin console: runs the string through the loose Persian
/// lookup so composite lines ("125 credits", "1 waiting · bank") and status
/// words are translated, and passes everything else through unchanged.
class AdminText extends StatelessWidget {
  const AdminText(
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

extension AdminFeedback on State {
  /// Says [message] in the person's language, like [AdminText] shows it.
  void tell(String message) => say(appL10n.dataLoose(message));

  /// Says why something could not be read. For `ref.listen`.
  void tellFailure(Object? _, AsyncValue<Object?> read) {
    if (read.hasError && !read.isLoading) tell('${read.error}');
  }
}
