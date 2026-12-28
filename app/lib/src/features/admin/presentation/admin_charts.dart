import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/corner_clip.dart';
import 'admin_widgets.dart';

class AdminLiveChart extends StatelessWidget {
  const AdminLiveChart({
    super.key,
    required this.label,
    required this.value,
    required this.samples,
    this.subtitle,
    this.max = 100,
    this.color,
  });
  final String label;
  final String value;
  final String? subtitle;
  final List<double> samples;
  final double max;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tone = color ?? AppColors.cyanOf(context);
    return Container(
      padding: context.insets(const EdgeInsets.all(20)),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Text(
                  context.l10n.dataLoose(label),
                  style: TextStyle(
                    fontSize: context.text.body,
                    fontWeight: context.weight(700),
                    color: scheme.onSurface,
                  ),
                ),
              ),
              Text(
                context.l10n.dataLoose(value),
                style: TextStyle(
                  color: tone,
                  fontSize: context.text.title,
                  letterSpacing: -.5,
                  fontWeight: context.weight(700),
                ),
              ),
            ],
          ),
          // On its own line so long readings wrap instead of overflowing.
          if (subtitle != null)
            Text(
              context.l10n.dataLoose(subtitle!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
            ),
          SizedBox(height: context.space(14)),
          SizedBox(
            height: 110,
            width: double.infinity,
            child: samples.isEmpty
                ? Center(
                    child: Text(context.l10n.waitingForSamples, style: TextStyle(color: scheme.onSurfaceVariant)),
                  )
                : CustomPaint(
                    painter: _LineChartPainter(samples: samples, max: max, color: tone, grid: scheme.outlineVariant),
                  ),
          ),
        ],
      ),
    );
  }
}

class _LineChartPainter extends CustomPainter {
  const _LineChartPainter({required this.samples, required this.max, required this.color, required this.grid});
  final List<double> samples;
  final double max;
  final Color color;
  final Color grid;

  @override
  void paint(Canvas canvas, Size size) {
    final gridPaint = Paint()
      ..color = grid.withValues(alpha: .4)
      ..strokeWidth = 1;
    for (final fraction in const [.25, .5, .75]) {
      final y = size.height * fraction;
      for (double x = 0; x < size.width; x += 8) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 3, size.width), y), gridPaint);
      }
    }
    final ceiling = math.max(1.0, max);
    Offset point(int i) => Offset(
      samples.length == 1 ? size.width : i / (samples.length - 1) * size.width,
      size.height - (samples[i].clamp(0, ceiling) / ceiling) * size.height,
    );
    // A smooth curve through the samples rather than sharp segments.
    final path = Path()..moveTo(point(0).dx, point(0).dy);
    for (var i = 1; i < samples.length; i++) {
      final a = point(i - 1);
      final b = point(i);
      final mid = (a.dx + b.dx) / 2;
      path.cubicTo(mid, a.dy, mid, b.dy, b.dx, b.dy);
    }
    final area = Path.from(path)
      ..lineTo(size.width, size.height)
      ..lineTo(samples.length == 1 ? size.width : 0, size.height)
      ..close();
    canvas.drawPath(
      area,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [color.withValues(alpha: .32), color.withValues(alpha: 0)],
        ).createShader(Offset.zero & size),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    final last = point(samples.length - 1);
    canvas.drawCircle(last, 7, Paint()..color = color.withValues(alpha: .25));
    canvas.drawCircle(last, 4, Paint()..color = color);
  }

  @override
  bool shouldRepaint(covariant _LineChartPainter oldDelegate) =>
      oldDelegate.samples != samples || oldDelegate.max != max || oldDelegate.color != color;
}

/// A labelled share of a chart.
class AdminChartSlice {
  const AdminChartSlice(this.label, this.value, this.color, {this.display});
  final String label;
  final double value;
  final Color color;

  /// How the value is written in legends; defaults to the rounded number.
  final String? display;
}

/// A ring chart with a figure in its centre. Segments sweep in on first
/// paint and glide to new proportions when the data changes.
class AdminDonutChart extends StatelessWidget {
  const AdminDonutChart({
    super.key,
    required this.slices,
    this.center,
    this.caption,
    this.size = 168,
    this.thickness = 22,
  });
  final List<AdminChartSlice> slices;
  final String? center;
  final String? caption;
  final double size;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = slices.fold<double>(0, (sum, s) => sum + math.max(0, s.value));
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: context.motion(800),
        curve: context.motionCurve,
        builder: (context, t, child) => CustomPaint(
          painter: _DonutPainter(
            slices: slices,
            total: total,
            progress: t,
            track: context.surfaceColor(SurfaceRole.inset),
            thickness: thickness,
          ),
          child: child,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(thickness + context.space(6)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (center != null)
                  FittedBox(
                    child: Text(
                      context.l10n.dataLoose(center!),
                      style: TextStyle(
                        fontSize: size * .17,
                        letterSpacing: -.5,
                        fontWeight: context.weight(700),
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                if (caption != null)
                  Text(
                    context.l10n.dataLoose(caption!),
                    textAlign: TextAlign.center,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DonutPainter extends CustomPainter {
  _DonutPainter({
    required this.slices,
    required this.total,
    required this.progress,
    required this.track,
    required this.thickness,
  });
  final List<AdminChartSlice> slices;
  final double total;
  final double progress;
  final Color track;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - thickness) / 2,
    );
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, 0, math.pi * 2, false, paint..color = track);
    if (total <= 0) return;
    final visible = slices.where((s) => s.value > 0).toList();
    // Round caps overlap neighbours; leave a gap so each segment stays
    // distinct, as the expressive spec draws them.
    final gap = visible.length > 1 ? thickness / rect.width * 1.6 : 0.0;
    var start = -math.pi / 2;
    for (final slice in visible) {
      final sweep = slice.value / total * math.pi * 2 * progress;
      final drawn = math.max(0.0, sweep - gap);
      if (drawn > 0) {
        canvas.drawArc(rect, start + gap / 2, drawn, false, paint..color = slice.color);
      } else if (sweep > 0) {
        canvas.drawArc(rect, start + sweep / 2, .0001, false, paint..color = slice.color);
      }
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _DonutPainter old) =>
      old.progress != progress || old.total != total || old.slices != slices || old.track != track;
}

/// The colour key for a chart, with each value and its share.
class AdminLegend extends StatelessWidget {
  const AdminLegend({super.key, required this.slices, this.showShare = true});
  final List<AdminChartSlice> slices;
  final bool showShare;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final total = slices.fold<double>(0, (sum, s) => sum + math.max(0, s.value));
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final s in slices)
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 5)),
            child: Row(
              children: [
                Container(
                  width: 12,
                  height: 12,
                  decoration: ShapeDecoration(color: s.color, shape: context.style.shapeOf(context.corners(4))),
                ),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: Text(
                    context.l10n.dataLoose(s.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: context.text.label),
                  ),
                ),
                SizedBox(width: context.space(8)),
                Text(
                  context.l10n.dataLoose(s.display ?? plain(s.value)),
                  style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(700)),
                ),
                if (showShare)
                  SizedBox(
                    width: 46,
                    child: Text(
                      total <= 0 ? '0%' : '${(s.value / total * 100).round()}%',
                      textAlign: TextAlign.end,
                      style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// How a whole divides: a donut beside its legend, or on narrow widths, where
/// a donut takes half the screen, the total over one divided bar.
class AdminDonutPanel extends StatelessWidget {
  const AdminDonutPanel({
    super.key,
    required this.slices,
    this.center,
    this.caption,
    this.size = 156,
    this.emptyLabel = 'No data yet',
  });
  final List<AdminChartSlice> slices;
  final String? center;
  final String? caption;
  final double size;
  final String emptyLabel;

  @override
  Widget build(BuildContext context) {
    final says = slices.any((s) => s.value > 0) ? caption : emptyLabel;
    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth < 380) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  if (center != null) ...[
                    Text(
                      context.l10n.dataLoose(center!),
                      style: TextStyle(
                        fontSize: context.text.title,
                        height: 1.2,
                        fontWeight: context.weight(700),
                        color: context.palette.ink,
                      ),
                    ),
                    SizedBox(width: context.space(6)),
                  ],
                  if (says != null)
                    Flexible(
                      child: Text(
                        context.l10n.dataLoose(says),
                        style: TextStyle(fontSize: context.text.label, color: context.palette.secondary),
                      ),
                    ),
                ],
              ),
              SizedBox(height: context.space(10)),
              AdminStackedBar(slices: slices, height: 10),
            ],
          );
        }
        return Row(
          children: [
            AdminDonutChart(slices: slices, center: center, caption: says, size: size),
            SizedBox(width: context.space(24)),
            Expanded(child: AdminLegend(slices: slices)),
          ],
        );
      },
    );
  }
}

/// Ranked horizontal bars, largest first.
class AdminBarList extends StatelessWidget {
  const AdminBarList({super.key, required this.items, this.maxItems = 6, this.empty = 'Nothing to rank yet.'});
  final List<AdminChartSlice> items;
  final int maxItems;
  final String empty;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sorted = [...items]..sort((a, b) => b.value.compareTo(a.value));
    final shown = sorted.take(maxItems).toList();
    final top = shown.isEmpty ? 0.0 : math.max(shown.first.value, 0.0);
    if (shown.isEmpty || top <= 0) {
      return Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 12)),
        child: Text(context.l10n.dataLoose(empty), style: TextStyle(color: scheme.onSurfaceVariant)),
      );
    }
    return Column(
      children: [
        for (final item in shown)
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 6)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.dataLoose(item.label),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(600)),
                      ),
                    ),
                    SizedBox(width: context.space(8)),
                    Text(
                      context.l10n.dataLoose(item.display ?? plain(item.value)),
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontWeight: context.weight(700),
                        color: scheme.onSurface,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: context.space(6)),
                AppMeter(value: item.value / top, color: item.color, height: 6),
              ],
            ),
          ),
      ],
    );
  }
}

/// One proportional bar split into coloured parts, with a legend.
class AdminStackedBar extends StatelessWidget {
  const AdminStackedBar({super.key, required this.slices, this.height = 16, this.legend = true});
  final List<AdminChartSlice> slices;
  final double height;
  final bool legend;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final visible = slices.where((s) => s.value > 0).toList();
    final total = visible.fold<double>(0, (sum, s) => sum + s.value);
    final bar = CornerClip(
      corners: BorderRadius.circular(height),
      child: SizedBox(
        height: height,
        child: total <= 0
            ? Container(color: context.surfaceColor(SurfaceRole.inset))
            : TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: context.motion(700),
                curve: context.motionCurve,
                builder: (context, t, _) => Row(
                  children: [
                    for (var i = 0; i < visible.length; i++) ...[
                      if (i > 0) SizedBox(width: context.space(3)),
                      Expanded(
                        flex: math.max(1, (visible[i].value / total * 1000 * t).round()),
                        child: Container(
                          decoration: ShapeDecoration(
                            color: visible[i].color,
                            shape: context.style.shapeOf(context.corners(4)),
                          ),
                        ),
                      ),
                    ],
                    if (t < 1) Expanded(flex: math.max(1, ((1 - t) * 1000).round()), child: const SizedBox()),
                  ],
                ),
              ),
      ),
    );
    if (!legend) return bar;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        bar,
        SizedBox(height: context.space(12)),
        Wrap(
          spacing: context.space(16),
          runSpacing: context.space(8),
          children: [
            for (final s in slices)
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 10,
                    height: 10,
                    decoration: ShapeDecoration(color: s.color, shape: context.style.shapeOf(context.corners(3))),
                  ),
                  SizedBox(width: context.space(6)),
                  Text(
                    '${context.l10n.dataLoose(s.label)} ',
                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                  ),
                  Text(
                    context.l10n.dataLoose(s.display ?? plain(s.value)),
                    style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700)),
                  ),
                ],
              ),
          ],
        ),
      ],
    );
  }
}

/// A 270° arc gauge for a ratio such as usage or a health score.
class AdminGauge extends StatelessWidget {
  const AdminGauge({
    super.key,
    required this.value,
    required this.label,
    this.display,
    this.color,
    this.size = 132,
    this.thickness = 14,
  });

  /// 0–1.
  final double value;
  final String label;
  final String? display;
  final Color? color;
  final double size;
  final double thickness;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final v = value.isFinite ? value.clamp(0.0, 1.0) : 0.0;
    final tint =
        color ??
        (v >= .9
            ? AppColors.dangerOf(context)
            : v >= .75
            ? AppColors.warningOf(context)
            : scheme.primary);
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(end: v),
        duration: context.motion(800),
        curve: context.motionCurve,
        builder: (context, t, child) => CustomPaint(
          painter: _GaugePainter(
            value: t,
            color: tint,
            track: context.surfaceColor(SurfaceRole.inset),
            thickness: thickness,
          ),
          child: child,
        ),
        child: Center(
          child: Padding(
            padding: EdgeInsets.all(thickness + context.space(4)),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                FittedBox(
                  child: Text(
                    context.l10n.dataLoose(display ?? '${(v * 100).round()}%'),
                    style: TextStyle(
                      fontSize: size * .2,
                      letterSpacing: -.5,
                      fontWeight: context.weight(700),
                      color: scheme.onSurface,
                    ),
                  ),
                ),
                Text(
                  context.l10n.dataLoose(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GaugePainter extends CustomPainter {
  _GaugePainter({required this.value, required this.color, required this.track, required this.thickness});
  final double value;
  final Color color;
  final Color track;
  final double thickness;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Rect.fromCircle(
      center: size.center(Offset.zero),
      radius: (math.min(size.width, size.height) - thickness) / 2,
    );
    const start = math.pi * .75;
    const sweep = math.pi * 1.5;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(rect, start, sweep, false, paint..color = track);
    if (value > 0) {
      canvas.drawArc(rect, start, sweep * value, false, paint..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant _GaugePainter old) => old.value != value || old.color != color || old.track != track;
}

/// One bar of an [AdminColumnChart], split into stacked parts.
class AdminColumn {
  const AdminColumn(this.label, this.parts);
  final String label;
  final List<AdminChartSlice> parts;
  double get total => parts.fold(0, (sum, p) => sum + math.max(0, p.value));
}

/// Vertical stacked columns, for counts over time.
class AdminColumnChart extends StatelessWidget {
  const AdminColumnChart({super.key, required this.columns, this.height = 120});
  final List<AdminColumn> columns;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final top = columns.fold<double>(0, (m, c) => math.max(m, c.total));
    return SizedBox(
      height: height + 22,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: 1),
        duration: context.motion(700),
        curve: context.motionCurve,
        builder: (context, t, _) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (var i = 0; i < columns.length; i++)
              Expanded(
                child: Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 2)),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Tooltip(
                        message:
                            '${columns[i].label}: ${columns[i].parts.map((p) => '${p.label} ${plain(p.value)}').join(', ')}',
                        child: Container(
                          height: math.max(4, top <= 0 ? 4 : columns[i].total / top * height * t),
                          clipBehavior: Clip.antiAlias,
                          decoration: ShapeDecoration(
                            color: context.surfaceColor(SurfaceRole.inset),
                            shape: context.style.shapeOf(context.corners(6)),
                          ),
                          child: Column(
                            children: [
                              for (final part in columns[i].parts.reversed)
                                if (part.value > 0)
                                  Expanded(
                                    flex: math.max(1, part.value.round()),
                                    child: Container(color: part.color),
                                  ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(height: context.space(6)),
                      SizedBox(
                        height: 16,
                        child: (i == 0 || i == columns.length - 1 || i == columns.length ~/ 2)
                            ? FittedBox(
                                child: Text(
                                  context.l10n.dataLoose(columns[i].label),
                                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                                ),
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
