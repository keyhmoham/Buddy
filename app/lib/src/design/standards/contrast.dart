import 'dart:math' as math;
import 'dart:ui';

const _white = Color(0xFFFFFFFF);
const _black = Color(0xFF000000);

/// Relative luminance as WCAG 2.2 defines it.
double relativeLuminance(Color c) {
  double channel(double v) => v <= .03928
      ? v / 12.92
      : math.pow((v + .055) / 1.055, 2.4).toDouble();
  return .2126 * channel(c.r) + .7152 * channel(c.g) + .0722 * channel(c.b);
}

/// WCAG contrast ratio between two opaque colours, from 1 to 21.
double contrastRatio(Color a, Color b) {
  final l1 = relativeLuminance(a), l2 = relativeLuminance(b);
  return (math.max(l1, l2) + .05) / (math.min(l1, l2) + .05);
}

/// Text or icon colour for content on [background]: [preferred] when it
/// already reaches [min] contrast, else the nearest shade of it that does,
/// else whichever of white and black reads best.
Color readableOn(Color background, Color preferred, double min) {
  if (contrastRatio(preferred, background) >= min) return preferred;
  final towards =
      contrastRatio(_white, background) >= contrastRatio(_black, background)
      ? _white
      : _black;
  for (var i = 1; i <= 20; i++) {
    final c = Color.lerp(preferred, towards, i / 20)!;
    if (contrastRatio(c, background) >= min) return c;
  }
  return towards;
}
