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

/// The one of black and white that reads better on all of [grounds].
Color bestInkOn(Iterable<Color> grounds) {
  double worst(Color ink) =>
      grounds.map((g) => contrastRatio(ink, g)).reduce(math.min);
  return worst(_white) >= worst(_black) ? _white : _black;
}

/// Text or icon colour for content on [background]: [preferred] when it
/// already reaches [min] contrast, else the nearest shade of it that does,
/// else whichever of white and black reads best.
Color readableOn(Color background, Color preferred, double min) =>
    readableOnAll([background], preferred, min);

/// [readableOn] for one ink on several [grounds].
Color readableOnAll(Iterable<Color> grounds, Color preferred, double min) =>
    firstShade(
      preferred,
      bestInkOn(grounds),
      (c) => grounds.every((g) => contrastRatio(c, g) >= min),
    );

/// The first shade on the way from [from] to [to] that is [good]; [to] when
/// none is.
Color firstShade(Color from, Color to, bool Function(Color) good) {
  for (var i = 0; i < 20; i++) {
    final c = i == 0 ? from : Color.lerp(from, to, i / 20)!;
    if (good(c)) return c;
  }
  return to;
}
