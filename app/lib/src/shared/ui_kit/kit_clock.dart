import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/theme_roles.dart';
import 'app_widgets.dart';
import 'charts/viz_canvas.dart';
import 'values.dart';

/// A live countdown to `to` (a date/time) or for `seconds`: days, hours,
/// minutes and seconds on tonal tiles. `done` fires when it reaches zero.
class KitCountdown extends StatefulWidget {
  const KitCountdown({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  State<KitCountdown> createState() => _KitCountdownState();
}

class _KitCountdownState extends State<KitCountdown> {
  late DateTime _target;
  Timer? _timer;
  bool _fired = false;

  @override
  void initState() {
    super.initState();
    _setTarget();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted) return;
      setState(() {});
      if (!_fired && !_target.isAfter(DateTime.now())) {
        _fired = true;
        fire(widget.on, 'done', {});
      }
    });
  }

  void _setTarget() {
    final to = asTime(widget.props['to'] ?? widget.props['until']);
    _target = to ?? DateTime.now().add(Duration(seconds: asInt(widget.props['seconds'], 0)));
  }

  @override
  void didUpdateWidget(KitCountdown old) {
    super.didUpdateWidget(old);
    if (old.props['to'] != widget.props['to'] || old.props['seconds'] != widget.props['seconds']) {
      _setTarget();
      _fired = false;
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    var left = _target.difference(DateTime.now());
    if (left.isNegative) left = Duration.zero;
    final size = '${widget.props['size'] ?? 'default'}';
    final hero = size == 'hero', compact = size == 'compact';
    final parts = <(int, String)>[
      if (left.inDays > 0 || widget.props['showDays'] == true) (left.inDays, 'days'),
      (left.inHours % 24, 'hours'),
      (left.inMinutes % 60, 'min'),
      if (widget.props['showSeconds'] != false) (left.inSeconds % 60, 'sec'),
    ];
    final numStyle =
        (hero
                ? theme.textTheme.displayMedium
                : (compact ? theme.textTheme.titleLarge : theme.textTheme.headlineMedium))!
            .copyWith(
              fontWeight: context.weight(700),
              fontFeatures: const [FontFeature.tabularFigures()],
              color: ThemeRoles.wellInk(context),
            );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.props['label'] != null) ...[
          Text(asText(widget.props['label']), style: theme.textTheme.labelLarge?.copyWith(color: s.onSurfaceVariant)),
          SizedBox(height: context.space(6)),
        ],
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (i, part) in parts.indexed) ...[
              if (i > 0) SizedBox(width: compact ? context.space(6) : context.space(8)),
              Container(
                constraints: BoxConstraints(minWidth: hero ? 96 : (compact ? 48 : 68)),
                padding: context.insets(EdgeInsets.symmetric(horizontal: compact ? 8 : 12, vertical: compact ? 6 : 10)),
                decoration: ShapeDecoration(
                  color: ThemeRoles.wellFill(context),
                  shape: context.style.shapeOf(BorderRadius.circular(compact ? 12 : 20)),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(part.$1.toString().padLeft(2, '0'), style: numStyle),
                    Text(
                      part.$2,
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: ThemeRoles.wellInk(context).withValues(alpha: .8),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

/// A live clock: analog (default) or digital, in a time zone (`utcOffset`
/// hours), with an optional label (a city).
class KitClock extends StatefulWidget {
  const KitClock({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  State<KitClock> createState() => _KitClockState();
}

class _KitClockState extends State<KitClock> {
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final offset = asNum(widget.props['utcOffset'])?.toDouble();
    final now = offset == null ? DateTime.now() : DateTime.now().toUtc().add(Duration(minutes: (offset * 60).round()));
    final label = widget.props['label'] == null ? null : asText(widget.props['label']);
    final seconds = asBool(widget.props['seconds'], true);
    String two(int n) => n.toString().padLeft(2, '0');
    if (widget.props['mode'] == 'digital') {
      final h24 = asBool(widget.props['hour24'], true);
      final h = h24 ? now.hour : (now.hour % 12 == 0 ? 12 : now.hour % 12);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '${two(h)}:${two(now.minute)}',
                  style: theme.textTheme.displayMedium?.copyWith(
                    fontWeight: context.weight(700),
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                if (seconds)
                  TextSpan(
                    text: ':${two(now.second)}',
                    style: theme.textTheme.headlineSmall?.copyWith(
                      color: s.onSurfaceVariant,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                if (!h24)
                  TextSpan(
                    text: now.hour < 12 ? ' AM' : ' PM',
                    style: theme.textTheme.titleMedium?.copyWith(color: s.onSurfaceVariant),
                  ),
              ],
            ),
          ),
          Text(
            [?label, formatValue(now.toIso8601String(), 'date')].join(' · '),
            style: theme.textTheme.bodyMedium?.copyWith(color: s.onSurfaceVariant),
          ),
        ],
      );
    }
    final size = asDouble(widget.props['size'], 160).clamp(64, 480).toDouble();
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox.square(
          dimension: size,
          child: CustomPaint(painter: _ClockPainter(now, s, seconds)),
        ),
        if (label != null) ...[
          SizedBox(height: context.space(8)),
          Text(label, style: theme.textTheme.titleSmall),
          Text(
            '${two(now.hour)}:${two(now.minute)}',
            style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
          ),
        ],
      ],
    );
  }
}

class _ClockPainter extends CustomPainter {
  _ClockPainter(this.now, this.s, this.seconds);
  final DateTime now;
  final ColorScheme s;
  final bool seconds;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final r = size.shortestSide / 2;
    canvas.drawCircle(c, r, Paint()..color = s.surfaceContainerHigh);
    for (var i = 0; i < 12; i++) {
      final a = i / 12 * 2 * math.pi;
      final dir = Offset(math.sin(a), -math.cos(a));
      canvas.drawLine(
        c + dir * r * (i % 3 == 0 ? .74 : .8),
        c + dir * r * .86,
        Paint()
          ..color = i % 3 == 0 ? s.onSurface : s.outline
          ..strokeWidth = i % 3 == 0 ? 3 : 1.5
          ..strokeCap = StrokeCap.round,
      );
    }
    void hand(double turns, double len, double w, Color color) {
      final a = turns * 2 * math.pi;
      canvas.drawLine(
        c - Offset(math.sin(a), -math.cos(a)) * r * .1,
        c + Offset(math.sin(a), -math.cos(a)) * r * len,
        Paint()
          ..color = color
          ..strokeWidth = w
          ..strokeCap = StrokeCap.round,
      );
    }

    final sec = now.second + now.millisecond / 1000;
    hand((now.hour % 12 + now.minute / 60) / 12, .5, r * .08, s.onSurface);
    hand((now.minute + sec / 60) / 60, .72, r * .055, s.onSurface);
    if (seconds) hand(sec / 60, .8, r * .025, s.primary);
    canvas.drawCircle(c, r * .05, Paint()..color = s.primary);
  }

  @override
  bool shouldRepaint(_ClockPainter old) => old.now != now || old.s != s;
}
