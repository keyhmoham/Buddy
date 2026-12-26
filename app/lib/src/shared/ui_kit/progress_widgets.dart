import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import 'palette.dart';
import 'values.dart';

/// Progress: a linear bar or a ring. A value ≤ 1 without `max` is a
/// fraction. The bar is the M3 Expressive one: rounded, a gap between the
/// active part and the track, a stop dot at the end, and with `wavy` an
/// animated wave on the active part.
class ProgressView extends StatelessWidget {
  const ProgressView({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final v = asNum(props['value'])?.toDouble();
    final max =
        asNum(props['max'])?.toDouble() ?? (v != null && v <= 1 ? 1 : 100);
    final t = v == null || max == 0 ? null : (v / max).clamp(0.0, 1.0);
    final color = p.parse(props['color'] ?? props['status']) ?? p.accent;
    final track = p.tonal(color, 1.5);
    final label = props['label'] == null ? null : asText(props['label']);
    final showValue = asBool(props['showValue'], true) && v != null;
    final wavy = asBool(props['wavy']) || props['variant'] == 'wavy';
    final text = showValue
        ? (props['format'] != null
              ? formatValue(v, props['format'] as String)
              : max == 1
              ? formatValue(v, 'percent')
              : max == 100
              ? '${formatValue(v, null)}%'
              : '${formatValue(v, null)} / ${formatValue(max, null)}')
        : null;
    if (props['variant'] == 'circular') {
      final size = asSize(props['size'], 56);
      return Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              children: [
                SizedBox(
                  width: size,
                  height: size,
                  child: CircularProgressIndicator(
                    value: t,
                    strokeWidth: math.max(4, size / 9),
                    color: color,
                    backgroundColor: track,
                    strokeCap: StrokeCap.round,
                  ),
                ),
                if (text != null)
                  Text(
                    text,
                    style: VizText.value(p).copyWith(
                      fontSize: math.max(10, size / 4.5),
                      fontWeight: context.weight(700),
                    ),
                  ),
              ],
            ),
          ),
          if (label != null)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 6)),
              child: Text(label, style: VizText.subtitle(p)),
            ),
        ],
      );
    }
    // In an unbounded row the bar takes a natural width rather than throwing.
    return LayoutBuilder(builder: (context, box) => SizedBox(
      width: box.maxWidth.isFinite ? null : 160,
      child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null || text != null)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Row(
              children: [
                if (label != null)
                  Expanded(
                    child: Text(
                      label,
                      overflow: TextOverflow.ellipsis,
                      style: p.font(
                        TextStyle(
                          fontSize: context.text.label,
                          fontWeight: context.weight(500),
                          color: p.textPrimary,
                        ),
                      ),
                    ),
                  ),
                if (text != null)
                  Text(
                    text,
                    style: VizText.value(
                      p,
                    ).copyWith(fontSize: context.text.label, fontWeight: context.weight(700)),
                  ),
              ],
            ),
          ),
        ExpressiveBar(
          value: t,
          color: color,
          track: track,
          thickness: asSize(props['thickness'], wavy ? 6 : 8).clamp(1, 48),
          wavy: wavy,
        ),
      ],
    )));
  }
}

/// The M3 Expressive linear progress bar: rounded ends, a gap between the
/// active part and the track, a stop dot at the track's end; [wavy] draws
/// the active part as a travelling wave. A null [value] sweeps
/// (indeterminate).
class ExpressiveBar extends StatefulWidget {
  const ExpressiveBar({
    super.key,
    required this.value,
    required this.color,
    required this.track,
    this.thickness = 8,
    this.wavy = false,
  });

  final double? value;
  final Color color;
  final Color track;
  final double thickness;
  final bool wavy;

  @override
  State<ExpressiveBar> createState() => _ExpressiveBarState();
}

class _ExpressiveBarState extends State<ExpressiveBar>
    with SingleTickerProviderStateMixin {
  late final AnimationController _phase = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  bool get _moving => widget.wavy || widget.value == null;

  @override
  void initState() {
    super.initState();
    if (_moving) _phase.repeat();
  }

  @override
  void didUpdateWidget(ExpressiveBar old) {
    super.didUpdateWidget(old);
    if (_moving && !_phase.isAnimating) _phase.repeat();
    if (!_moving && _phase.isAnimating) _phase.stop();
  }

  @override
  void dispose() {
    _phase.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final height = widget.wavy ? widget.thickness * 2.4 : widget.thickness;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: widget.value ?? 0),
      duration: context.motion(600),
      curve: context.motionCurve,
      builder: (context, t, _) => SizedBox(
        height: height,
        child: RepaintBoundary(
          child: CustomPaint(
            painter: _BarPainter(
              value: widget.value == null ? null : t,
              phase: _phase,
              color: widget.color,
              track: widget.track,
              thickness: widget.thickness,
              wavy: widget.wavy,
            ),
          ),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter({
    required this.value,
    required this.phase,
    required this.color,
    required this.track,
    required this.thickness,
    required this.wavy,
  }) : super(repaint: phase);

  final double? value;
  final Animation<double> phase;
  final Color color;
  final Color track;
  final double thickness;
  final bool wavy;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final cy = size.height / 2;
    final half = thickness / 2;
    final gap = thickness * 0.75;
    final stroke = Paint()
      ..strokeWidth = thickness
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;
    double start = 0, end;
    if (value == null) {
      // Indeterminate: a segment sweeping across.
      final x = phase.value * 1.6 - 0.3;
      start = (x * w).clamp(0, w);
      end = ((x + 0.35) * w).clamp(0, w);
    } else {
      end = value! * w;
    }
    final activeFrom = start + half, activeTo = end - half;
    // Track: everything not active, apart by the gap.
    void line(double a, double b, Color c) {
      if (b - a < 0.5) return;
      canvas.drawLine(Offset(a, cy), Offset(b, cy), stroke..color = c);
    }

    if (value == null) {
      line(half, start - gap - half, track);
      line(end + gap + half, w - half, track);
    } else {
      line(math.max(half, end + gap + half), w - half, track);
      // The stop dot marks where the track ends.
      if (value! < 0.98) {
        canvas.drawCircle(
          Offset(w - half, cy),
          thickness * 0.22,
          Paint()..color = color,
        );
      }
    }
    if (activeTo <= activeFrom) {
      if (end - start > 0) {
        canvas.drawCircle(
          Offset((start + end) / 2, cy),
          half,
          Paint()..color = color,
        );
      }
      return;
    }
    if (!wavy) {
      line(activeFrom, activeTo, color);
      return;
    }
    final amp = thickness * 0.55;
    const wave = 28.0;
    final shift = phase.value * wave;
    final path = Path();
    for (var x = activeFrom; x <= activeTo; x += 1) {
      // The wave flattens into its ends.
      final fade = math.min(1.0, math.min(x - activeFrom, activeTo - x) / wave);
      final y = cy + math.sin((x - shift) / wave * 2 * math.pi) * amp * fade;
      x == activeFrom ? path.moveTo(x, y) : path.lineTo(x, y);
    }
    canvas.drawPath(path, stroke..color = color);
  }

  @override
  bool shouldRepaint(_BarPainter old) =>
      old.value != value ||
      old.color != color ||
      old.track != track ||
      old.wavy != wavy ||
      old.thickness != thickness;
}

/// Stars: [value] of [max], with halves.
class RatingView extends StatelessWidget {
  const RatingView({super.key, required this.props, this.onChange});
  final Map<String, dynamic> props;
  final void Function(int value)? onChange;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final v = asDouble(props['value'], 0);
    final max = asInt(props['max'], 5).clamp(1, 10);
    final size = asSize(props['size'], 20).clamp(8, 96).toDouble();
    final color = p.parse(props['color']) ?? VizPalette.warning;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 1; i <= max; i++)
          GestureDetector(
            onTap: onChange == null ? null : () => onChange!(i),
            child: Icon(
              v >= i
                  ? AppIcons.starFilled
                  : v >= i - 0.5
                      ? AppIcons.starHalf
                      : AppIcons.star,
              size: size,
              color: v >= i - 0.5 ? color : p.textMuted,
            ),
          ),
        if (asBool(props['showValue']))
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 6)),
            child: Text(formatValue(v, 'number:1'), style: VizText.value(p)),
          ),
      ],
    );
  }
}
