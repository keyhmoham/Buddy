/// The chrome every chart shares: title and subtitle, the legend, the hover
/// tooltip.
library;

import 'package:flutter/material.dart';

import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../palette.dart';

/// One entry of a legend or a tooltip.
class LegendItem {
  const LegendItem(this.label, this.color, {this.line = false, this.value});
  final String label;
  final Color color;

  /// Drawn as a short line key (line charts) rather than a square.
  final bool line;

  /// A formatted value (tooltips).
  final String? value;
}

class ChartFrame extends StatelessWidget {
  const ChartFrame({
    super.key,
    this.title,
    this.subtitle,
    this.legend = const [],
    required this.child,
  });

  final String? title;
  final String? subtitle;
  final List<LegendItem> legend;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (title != null && title!.isNotEmpty)
          Text(title!, style: VizText.title(p)),
        if (subtitle != null && subtitle!.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 2)),
            child: Text(subtitle!, style: VizText.subtitle(p)),
          ),
        if (legend.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: Legend(items: legend),
          ),
        if ((title ?? '').isNotEmpty ||
            (subtitle ?? '').isNotEmpty ||
            legend.isNotEmpty)
          SizedBox(height: context.space(8)),
        child,
      ],
    );
  }
}

class Legend extends StatelessWidget {
  const Legend({super.key, required this.items});
  final List<LegendItem> items;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    return Wrap(
      spacing: context.space(14),
      runSpacing: context.space(6),
      children: [
        for (final item in items)
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Swatch(color: item.color, line: item.line),
              SizedBox(width: context.space(6)),
              Text(item.label, style: VizText.label(p).copyWith(fontSize: 12)),
              if (item.value != null) ...[
                SizedBox(width: context.space(6)),
                Text(item.value!, style: VizText.value(p)),
              ],
            ],
          ),
      ],
    );
  }
}

class Swatch extends StatelessWidget {
  const Swatch({super.key, required this.color, this.line = false});
  final Color color;
  final bool line;

  @override
  Widget build(BuildContext context) => Container(
        width: line ? 14 : 10,
        height: line ? 3 : 10,
        decoration: ShapeDecoration(
          color: color,
          shape: context.style.shapeOf(BorderRadius.circular(line ? 2 : 3)),
        ),
      );
}

/// A tooltip card: a header, then one row per item.
class ChartTooltip extends StatelessWidget {
  const ChartTooltip({super.key, this.header, required this.items});
  final String? header;
  final List<LegendItem> items;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    return IgnorePointer(
      child: Container(
        constraints: const BoxConstraints(maxWidth: 260),
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 8)),
        decoration: ShapeDecoration(
          color: p.dark ? const Color(0xFF262624) : Colors.white,
          shape: context.style.shapeOf(context.corners(8), side: BorderSide(color: p.grid)),
          shadows: const [
            BoxShadow(
                color: Color(0x22000000), blurRadius: 12, offset: Offset(0, 4))
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (header != null && header!.isNotEmpty)
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 4)),
                child: Text(header!,
                    style: VizText.label(p)
                        .copyWith(fontSize: 12, fontWeight: context.weight(600))),
              ),
            for (final item in items)
              Padding(
                padding: context.insets(const EdgeInsets.symmetric(vertical: 1.5)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Swatch(color: item.color, line: item.line),
                    SizedBox(width: context.space(6)),
                    Flexible(
                      child: Text(item.label,
                          overflow: TextOverflow.ellipsis,
                          style: VizText.label(p).copyWith(fontSize: 12)),
                    ),
                    SizedBox(width: context.space(12)),
                    Text(item.value ?? '', style: VizText.value(p)),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Places a tooltip next to [anchor], flipped and clamped to stay inside.
class TooltipLayout extends SingleChildLayoutDelegate {
  TooltipLayout(this.anchor);
  final Offset anchor;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      constraints.loosen();

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final Size(:width, :height) = childSize;
    var x = anchor.dx + 14;
    if (x + width > size.width) x = anchor.dx - 14 - width;
    var y = anchor.dy - height / 2;
    x = x.clamp(0, (size.width - width).clamp(0, double.infinity));
    y = y.clamp(0, (size.height - height).clamp(0, double.infinity));
    return Offset(x.toDouble(), y.toDouble());
  }

  @override
  bool shouldRelayout(TooltipLayout old) => old.anchor != anchor;
}

/// Measures [text] in [style].
Size measureText(String text, TextStyle style) {
  final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1)
    ..layout();
  return tp.size;
}

/// Paints [text] with its top-left at [at] (or aligned by [align]: -1 left,
/// 0 center, 1 right of [at].dx; [valign] likewise for y).
void paintText(Canvas canvas, String text, Offset at, TextStyle style,
    {double align = -1, double valign = -1, double? maxWidth}) {
  final tp = TextPainter(
      text: TextSpan(text: text, style: style),
      textDirection: TextDirection.ltr,
      maxLines: 1,
      ellipsis: '…')
    ..layout(maxWidth: maxWidth ?? double.infinity);
  final dx = at.dx - (align + 1) / 2 * tp.width;
  final dy = at.dy - (valign + 1) / 2 * tp.height;
  tp.paint(canvas, Offset(dx, dy));
}

/// A rect with only the corners at the data end rounded (4px): the end away
/// from the baseline.
RRect barRect(Rect r, {required bool vertical, required bool positive}) {
  const radius = Radius.circular(4);
  final rad = Radius.circular(
      [radius.x, r.width / 2, r.height / 2].reduce((a, b) => a < b ? a : b));
  if (vertical) {
    return positive
        ? RRect.fromRectAndCorners(r, topLeft: rad, topRight: rad)
        : RRect.fromRectAndCorners(r, bottomLeft: rad, bottomRight: rad);
  }
  return positive
      ? RRect.fromRectAndCorners(r, topRight: rad, bottomRight: rad)
      : RRect.fromRectAndCorners(r, topLeft: rad, bottomLeft: rad);
}

/// An empty-state box for a chart without data.
class NoData extends StatelessWidget {
  const NoData({super.key, this.height = 120, this.text = 'No data'});
  final double height;
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    return SizedBox(
      height: height,
      child: Center(child: Text(text, style: VizText.subtitle(p))),
    );
  }
}

/// What stands where a chart could not be drawn: a small note in the chart's
/// own frame, so one odd payload never turns the message into a grey box.
class ChartFallback extends StatelessWidget {
  const ChartFallback({super.key, this.title, this.height = 72});
  final String? title;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    return ChartFrame(
      title: title,
      child: SizedBox(
        height: height,
        child: Center(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(AppIcons.chartColumn,
                  size: context.iconSize(16), color: p.scheme.onSurfaceVariant),
              SizedBox(width: context.space(6)),
              Flexible(
                child: Text("This chart couldn't be drawn",
                    style: VizText.subtitle(p)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
