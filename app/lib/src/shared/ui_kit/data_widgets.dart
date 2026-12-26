/// Figures and small data views: stat tiles, trends, badges, avatars,
/// progress, ratings, key–value lists, timelines and callouts.
library;

import 'package:buddy/src/elpian/core/lenient.dart';
import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import 'charts/polar_charts.dart';
import 'palette.dart';
import 'values.dart';
import '../../design/theme/shapes.dart';

/// A signed number with an arrow, colored by direction (green up, red
/// down; [goodDown] inverts it). The arrow carries the direction too, so
/// color is never alone.
class TrendText extends StatelessWidget {
  const TrendText({
    super.key,
    required this.value,
    this.format,
    this.style,
    this.goodDown = false,
    this.arrow = true,
    this.suffix,
  });

  final num? value;
  final String? format;
  final TextStyle? style;
  final bool goodDown;
  final bool arrow;
  final String? suffix;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final v = value;
    if (v == null) return const SizedBox.shrink();
    final up = v > 0, down = v < 0;
    final good = goodDown ? down : up;
    final color = up || down
        ? (good ? VizPalette.good : VizPalette.critical)
        : p.textSecondary;
    final base = (style ?? VizText.value(p)).copyWith(color: color);
    final f = format ?? '+number';
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (arrow && (up || down))
          Icon(up ? AppIcons.chevronUp : AppIcons.chevronDown,
              size: (base.fontSize ?? 13) + 6, color: color),
        Flexible(
          child: Text(
            '${formatValue(v, f.startsWith('+') ? f : '+$f')}${suffix == null ? '' : ' $suffix'}',
            overflow: TextOverflow.ellipsis,
            style: base,
          ),
        ),
      ],
    );
  }
}

/// A pill-shaped label (a badge, a tag, a status).
class Pill extends StatelessWidget {
  const Pill({
    super.key,
    required this.text,
    required this.color,
    this.variant = 'tonal',
    this.icon,
    this.dot = true,
  });

  final String text;
  final Color color;

  /// tonal (default), filled, outline.
  final String variant;
  final IconData? icon;

  /// Whether a tonal or outlined pill without an icon shows a color dot.
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final filled = variant == 'filled';
    final outline = variant == 'outline' || variant == 'outlined';
    final bg = filled
        ? color
        : outline
        ? Colors.transparent
        : p.tonal(color);
    final fg = filled ? VizPalette.onFill(color) : p.onTonal(color);
    return AnimatedContainer(
      duration: context.motion(220),
      curve: Curves.easeInOutCubicEmphasized,
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 10, vertical: 4)),
      decoration: ShapeDecoration(
        color: bg,
        shape: context.style.shapeOf(context.corners(999), side: outline ? BorderSide(color: color.withValues(alpha: 0.7)) : BorderSide.none),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: context.iconSize(14), color: filled ? fg : color),
            SizedBox(width: context.space(4)),
          ] else if (!filled && dot) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: color, shape: BoxShape.circle),
            ),
            SizedBox(width: context.space(6)),
          ],
          Flexible(
            child: Text(
              text,
              overflow: TextOverflow.ellipsis,
              style: p.font(
                TextStyle(
                  fontSize: context.text.small,
                  height: 1.3,
                  fontWeight: context.weight(600),
                  letterSpacing: 0.1,
                  color: fg,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  static Widget fromProps(Map<String, dynamic> props, VizPalette p) => Pill(
    text: asText(props['text'] ?? props['label'] ?? props['value']),
    color: p.parse(props['color'] ?? props['status']) ?? p.accent,
    variant: '${props['variant'] ?? 'tonal'}',
    icon: iconFor(props['icon']),
    dot: asBool(props['dot'], props['status'] != null),
  );
}

class KitAvatar extends StatelessWidget {
  const KitAvatar({
    super.key,
    this.name = '',
    this.url,
    this.size = 36,
    this.color,
  });
  final String name;
  final String? url;
  final double size;
  final Color? color;

  static Widget fromProps(Map<String, dynamic> props, VizPalette p) =>
      KitAvatar(
        name: asText(props['name'] ?? props['label']),
        url: looseStr(props['url']) ?? looseStr(props['image']),
        size: asSize(props['size'], 36),
        color: p.parse(props['color']),
      );

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final words = name.trim().split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = words
        .take(2)
        .map((w) => w.characters.first.toUpperCase())
        .join();
    final hue =
        color ?? p.series(name.codeUnits.fold<int>(0, (a, b) => a + b) % 8);
    // Tonal: a soft fill of the hue with its ink, as M3 avatars are drawn.
    final fallback = Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.tonal(hue, 1.6),
        shape: BoxShape.circle,
      ),
      child: Text(
        initials,
        style: p.font(
          TextStyle(
            fontSize: size * 0.38,
            fontWeight: context.weight(700),
            color: p.onTonal(hue),
          ),
        ),
      ),
    );
    if (url == null || url!.isEmpty) return fallback;
    return ClipOval(
      child: Image.network(
        url!,
        width: size,
        height: size,
        fit: BoxFit.cover,
        errorBuilder: (_, __, ___) => fallback,
      ),
    );
  }
}

/// A stat tile: label, value (auto-compacted), an optional delta against a
/// named period, and an optional trend sparkline. The icon sits in a tonal
/// rounded square; the delta is a tonal chip with its arrow.
class StatTile extends StatelessWidget {
  const StatTile({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final size = '${props['size'] ?? 'default'}';
    final hero = size == 'hero';
    final compact = size == 'compact';
    final raw = props['value'] ??
        props['text'] ??
        props['content'] ??
        props['amount'] ??
        props['reading'];
    final format = looseStr(props['format']);
    final value = format == null && raw is num && raw.abs() >= 10000
        ? formatCompact(raw)
        : formatValue(raw, format);
    final delta = asNum(props['delta']);
    final trend = asList(props['trend']);
    final icon = iconFor(props['icon']);
    final status = looseStr(props['status']);
    final accent =
        p.parse(props['color']) ??
        (status != null ? p.status(status) : p.accent);
    final goodDown = props['goodDirection'] == 'down';
    final label = Text(
      asText(props['label'] ?? props['title'] ?? props['name']),
      overflow: TextOverflow.ellipsis,
      maxLines: 1,
      style: p.font(
        TextStyle(
          fontSize: compact ? context.text.small : context.text.label,
          fontWeight: context.weight(500),
          letterSpacing: 0.1,
          color: p.textSecondary,
        ),
      ),
    );
    final iconBox = compact ? 28.0 : 36.0;
    // Inside a Row (unbounded width) a flexible label would throw: there the
    // tile takes its natural width.
    return LayoutBuilder(builder: (context, box) => Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            if (icon != null) ...[
              Container(
                width: iconBox,
                height: iconBox,
                decoration: ShapeDecoration(
                  color: p.tonal(accent, 1.3),
                  shape: context.style.shape(iconBox * 0.32),
                ),
                child: Icon(
                  icon,
                  size: iconBox * 0.55,
                  color: p.onTonal(accent),
                ),
              ),
              SizedBox(width: compact ? context.space(8) : context.space(10)),
            ],
            if (box.maxWidth.isFinite) Expanded(child: label) else label,
          ],
        ),
        SizedBox(height: compact ? context.space(4) : context.space(8)),
        // Big figures shrink to fit rather than lose digits.
        FittedBox(
          fit: BoxFit.scaleDown,
          alignment: AlignmentDirectional.centerStart,
          child: Text(
            value,
            maxLines: 1,
            style: p.font(
              TextStyle(
                fontSize: hero
                    ? 52
                    : compact
                    ? 22
                    : 32,
                height: 1.05,
                letterSpacing: hero ? -1.2 : (compact ? -0.2 : -0.6),
                fontWeight: hero ? context.weight(700) : context.weight(600),
                fontFeatures: const [FontFeature.tabularFigures()],
                color: p.textPrimary,
              ),
            ),
          ),
        ),
        if (delta != null ||
            props['deltaLabel'] != null ||
            props['caption'] != null)
          Padding(
            padding: context.insets(EdgeInsets.only(top: compact ? 4 : 8)),
            child: Wrap(
              spacing: context.space(6),
              runSpacing: context.space(4),
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (delta != null)
                  _DeltaChip(
                    delta: delta,
                    format: looseStr(props['deltaFormat']),
                    goodDown: goodDown,
                  ),
                if (props['deltaLabel'] != null || props['caption'] != null)
                  Text(
                    asText(props['deltaLabel'] ?? props['caption']),
                    overflow: TextOverflow.ellipsis,
                    style: p.font(TextStyle(fontSize: context.text.small, color: p.textMuted)),
                  ),
              ],
            ),
          ),
        if (trend.length > 1)
          Padding(
            padding: context.insets(EdgeInsets.only(top: compact ? 6 : 10)),
            child: Sparkline(
              values: [
                for (final t in trend)
                  asNum(t is Map ? t['value'] : t)?.toDouble(),
              ],
              height: hero ? 56 : (compact ? 24 : 36),
              color: accent,
              area: true,
            ),
          ),
      ],
    ));
  }
}

/// A delta as a small tonal chip: arrow and signed value, green when it
/// moves the good way.
class _DeltaChip extends StatelessWidget {
  const _DeltaChip({required this.delta, this.format, this.goodDown = false});
  final num delta;
  final String? format;
  final bool goodDown;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final up = delta > 0, down = delta < 0;
    final good = goodDown ? down : up;
    final color = up || down
        ? (good ? VizPalette.good : VizPalette.critical)
        : p.textSecondary;
    final f = format ?? '+number';
    return Container(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(4, 2, 8, 2)),
      decoration: ShapeDecoration(
        color: p.tonal(color),
        shape: context.style.shapeOf(context.corners(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            up
                ? AppIcons.arrowUp
                : down
                ? AppIcons.arrowDown
                : AppIcons.minus,
            size: context.iconSize(14),
            color: p.onTonal(color),
          ),
          SizedBox(width: context.space(2)),
          Text(
            formatValue(delta, f.startsWith('+') ? f : '+$f'),
            style: p.font(
              TextStyle(
                fontSize: context.text.small,
                fontWeight: context.weight(700),
                fontFeatures: const [FontFeature.tabularFigures()],
                color: p.onTonal(color),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A highlighted message: info, good, warning or critical, with its icon
/// on a tonal container (no side stripe).
class Callout extends StatelessWidget {
  const Callout({super.key, required this.props, this.children = const []});
  final Map<String, dynamic> props;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final severity = '${props['severity'] ?? props['status'] ?? 'info'}';
    final color =
        p.parse(props['color']) ??
        (severity == 'info' ? p.accent : p.status(severity));
    final icon =
        iconFor(props['icon']) ??
        switch (severity) {
          'good' || 'success' => AppIcons.circleCheck,
          'warning' => AppIcons.warning,
          'critical' || 'error' || 'serious' => AppIcons.circleAlert,
          _ => AppIcons.info,
        };
    final ink = p.onTonal(color);
    return Container(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 14, 16, 14)),
      decoration: ShapeDecoration(
        color: p.tonal(color),
        shape: context.style.shapeOf(context.corners(20)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: p.tonal(color, 2.4),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: context.iconSize(18), color: ink),
          ),
          SizedBox(width: context.space(12)),
          Expanded(
            child: Padding(
              padding: context.insets(const EdgeInsets.only(top: 5)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (props['title'] != null &&
                      asText(props['title']).isNotEmpty)
                    Text(
                      asText(props['title']),
                      style: p.font(
                        TextStyle(
                          fontSize: context.text.body,
                          height: 1.3,
                          fontWeight: context.weight(700),
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  if (props['text'] != null)
                    Padding(
                      padding: context.insets(EdgeInsets.only(
                        top: props['title'] != null ? 4 : 0,
                      )),
                      child: Text(
                        asText(props['text']),
                        style: p.font(
                          TextStyle(
                            fontSize: context.text.label,
                            height: 1.4,
                            color: p.textSecondary,
                          ),
                        ),
                      ),
                    ),
                  if (children.isNotEmpty) ...[
                    SizedBox(height: context.space(10)),
                    ...children,
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
