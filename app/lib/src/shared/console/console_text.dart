import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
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

  Widget _row(List<Widget> line, int count) {
    final sections = line.whereType<ConsoleSection>().toList();
    // The title lines of neighbours take the same room, drawn or not.
    final about = sections.any((s) => (s.subtitle ?? '').isNotEmpty);
    final lead = sections.firstOrNull;
    Widget fitted(Widget child) {
      if (child is ConsoleSection) {
        return ConsoleSection(
          title: child.title,
          subtitle: (child.subtitle ?? '').isEmpty && about ? ' ' : child.subtitle,
          trailing: child.trailing,
          more: child.more,
          onMore: child.onMore,
          fill: true,
          child: child.child,
        );
      }
      if (child is ConsoleFigure && lead != null) {
        return LayoutBuilder(
          builder: (context, constraints) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Opacity(
                opacity: 0,
                child: ExcludeSemantics(child: ConsoleTitle(lead.title, subtitle: about ? ' ' : null)),
              ),
              if (constraints.hasBoundedHeight) Expanded(child: child) else child,
            ],
          ),
        );
      }
      return child;
    }

    return EqualHeightRow(
      spacing: spacing,
      children: [for (var i = 0; i < count; i++) i < line.length ? fitted(line[i]) : const SizedBox.shrink()],
    );
  }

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
      if (count > 1) {
        // Cards side by side start on one line, end on one line and share the
        // columns, also on the last row.
        return Column(
          children: [
            for (final (i, line) in children.slices(count).indexed) ...[
              if (i > 0) SizedBox(height: spacing),
              _row(line, count),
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

/// Cells of one width, side by side, all as tall as the tallest. Unlike
/// [IntrinsicHeight] it asks no cell for intrinsic sizes (a chart that reads
/// its width cannot give them): it lays each out once to see its height, and
/// again at the tallest.
class EqualHeightRow extends MultiChildRenderObjectWidget {
  const EqualHeightRow({super.key, required this.spacing, required super.children});
  final double spacing;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderEqualHeightRow(spacing);

  @override
  void updateRenderObject(BuildContext context, _RenderEqualHeightRow renderObject) => renderObject.spacing = spacing;
}

class _RowData extends ContainerBoxParentData<RenderBox> {}

class _RenderEqualHeightRow extends RenderBox
    with ContainerRenderObjectMixin<RenderBox, _RowData>, RenderBoxContainerDefaultsMixin<RenderBox, _RowData> {
  _RenderEqualHeightRow(this._spacing);

  double _spacing;
  set spacing(double value) {
    if (value == _spacing) return;
    _spacing = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _RowData) child.parentData = _RowData();
  }

  double _cell(BoxConstraints c) => (c.maxWidth - _spacing * (childCount - 1)) / childCount;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final w = _cell(constraints);
    var h = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      h = math.max(h, child.getDryLayout(BoxConstraints(minWidth: w, maxWidth: w)).height);
    }
    return constraints.constrain(Size(constraints.maxWidth, h));
  }

  @override
  void performLayout() {
    final w = _cell(constraints);
    var h = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(BoxConstraints(minWidth: w, maxWidth: w), parentUsesSize: true);
      h = math.max(h, child.size.height);
    }
    var x = 0.0;
    for (var child = firstChild; child != null; child = childAfter(child)) {
      child.layout(BoxConstraints.tightFor(width: w, height: h));
      (child.parentData! as _RowData).offset = Offset(x, 0);
      x += w + _spacing;
    }
    size = constraints.constrain(Size(constraints.maxWidth, h));
  }

  @override
  void paint(PaintingContext context, Offset offset) => defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
