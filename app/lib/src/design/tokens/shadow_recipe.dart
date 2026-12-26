import 'package:flutter/material.dart';
import '../customization/theme_pack.dart';
import 'control_recipe.dart';

@immutable
class ShadowRecipe {
  const ShadowRecipe({
    this.blur = 18,
    this.y = 8,
    this.x = 0,
    this.alpha = 0.12,
    this.hard = false,
  });

  final double blur;
  final double y;
  final double x;
  final double alpha;
  final bool hard;

  List<BoxShadow> resolve(ColorScheme scheme, {Color? accent}) {
    if (alpha <= 0 && blur <= 0) return const [];
    final dark = scheme.brightness == Brightness.dark;
    if (hard) {
      return [
        BoxShadow(
          color: (accent ?? scheme.onSurface)
              .withValues(alpha: alpha.clamp(0, 1)),
          offset: Offset(x, y),
          blurRadius: 0,
        ),
      ];
    }
    // Nav / elevated chrome: accent bloom (never a pale wash in dark mode).
    if (accent != null) {
      final bloom = (dark ? (alpha * 1.8).clamp(0.16, 0.42) : alpha)
          .clamp(0.0, 1.0)
          .toDouble();
      return [
        BoxShadow(
          color: Colors.black.withValues(alpha: dark ? .38 : alpha * .75),
          blurRadius: blur,
          offset: Offset(x, y),
        ),
        BoxShadow(
          color: accent.withValues(alpha: bloom),
          blurRadius: blur * 1.15,
          spreadRadius: -2,
          offset: Offset(x, y * .55),
        ),
      ];
    }
    return [
      BoxShadow(
        color: Colors.black.withValues(alpha: dark ? (alpha * 2).clamp(0.2, 0.45) : alpha),
        blurRadius: blur,
        offset: Offset(x, y),
      ),
    ];
  }

  Map<String, dynamic> toJson() => {
        'blur': blur,
        'y': y,
        'x': x,
        'alpha': alpha,
        if (hard) 'hard': true,
      };

  factory ShadowRecipe.fromJson(Map<String, dynamic> json) => ShadowRecipe(
        blur: parseDouble(json['blur'], 18),
        y: parseDouble(json['y'], 8),
        x: parseDouble(json['x'], 0),
        alpha: parseDouble(json['alpha'], 0.12),
        hard: json['hard'] == true,
      );
}

@immutable
class InteractionRecipe {
  const InteractionRecipe({
    this.ink = InkKind.ripple,
    this.pressScale = 1,
    this.hoverAlpha = 0.08,
    this.durationMs = 180,
    this.curve = MotionCurveKind.standard,
    this.hoverLift = 0,
    this.focusRing = 0,
  });

  final InkKind ink;
  final double pressScale;
  final double hoverAlpha;
  final int durationMs;
  final MotionCurveKind curve;
  final double hoverLift;
  final double focusRing;

  ControlMotion get asMotion => ControlMotion(
        durationMs: durationMs,
        curve: curve,
        pressScale: pressScale,
        hoverLift: hoverLift,
      );

  Map<String, dynamic> toJson() => {
        'ink': ink.name,
        if (pressScale != 1) 'press_scale': pressScale,
        'hover_alpha': hoverAlpha,
        if (durationMs != 180) 'duration_ms': durationMs,
        if (curve != MotionCurveKind.standard) 'curve': curve.name,
        if (hoverLift != 0) 'hover_lift': hoverLift,
        if (focusRing > 0) 'focus_ring': focusRing,
      };

  factory InteractionRecipe.fromJson(Map<String, dynamic> json) =>
      InteractionRecipe(
        ink: ControlRecipe.inkOf(json['ink'], InkKind.ripple),
        pressScale: parseDouble(json['press_scale'], 1),
        hoverAlpha: parseDouble(json['hover_alpha'], 0.08),
        durationMs: parseInt(json['duration_ms'], 180),
        curve: ControlMotion.curveOf(json['curve']),
        hoverLift: parseDouble(json['hover_lift'], 0),
        focusRing: parseDouble(json['focus_ring'], 0),
      );
}
