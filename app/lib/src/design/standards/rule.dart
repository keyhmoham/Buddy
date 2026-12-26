import 'dart:ui';

/// Where a rule comes from, so that a designer can read the original.
enum StandardSource {
  wcagContrast(
    'WCAG 2.2, 1.4.3 Contrast (Minimum)',
    'https://www.w3.org/TR/WCAG22/#contrast-minimum',
  ),
  wcagEnhancedContrast(
    'WCAG 2.2, 1.4.6 Contrast (Enhanced)',
    'https://www.w3.org/TR/WCAG22/#contrast-enhanced',
  ),
  wcagShapes(
    'WCAG 2.2, 1.4.11 Non-text Contrast',
    'https://www.w3.org/TR/WCAG22/#non-text-contrast',
  ),
  wcagTextSpacing(
    'WCAG 2.2, 1.4.12 Text Spacing',
    'https://www.w3.org/TR/WCAG22/#text-spacing',
  ),
  wcagReading(
    'WCAG 2.2, 1.4.8 Visual Presentation',
    'https://www.w3.org/TR/WCAG22/#visual-presentation',
  ),
  wcagTarget(
    'WCAG 2.2, 2.5.8 Target Size (Minimum)',
    'https://www.w3.org/TR/WCAG22/#target-size-minimum',
  ),
  wcagMotion(
    'WCAG 2.2, 2.3.3 Animation from Interactions',
    'https://www.w3.org/TR/WCAG22/#animation-from-interactions',
  ),
  wcagFocus(
    'WCAG 2.2, 2.4.13 Focus Appearance',
    'https://www.w3.org/TR/WCAG22/#focus-appearance',
  ),
  touchTarget(
    'Android accessibility, touch targets of 48 dp',
    'https://support.google.com/accessibility/android/answer/7101858',
  ),
  platformText(
    'Apple Human Interface Guidelines, Typography',
    'https://developer.apple.com/design/human-interface-guidelines/typography',
  ),
  spacingGrid(
    'Material Design 3, Spacing',
    'https://m3.material.io/foundations/layout/understanding-layout/spacing',
  ),
  motionLength(
    'Material Design 3, Easing and duration',
    'https://m3.material.io/styles/motion/easing-and-duration/tokens-specs',
  ),
  windowSizes(
    'Material Design 3, Window size classes',
    'https://m3.material.io/foundations/layout/applying-layout/window-size-classes',
  ),

  /// Not from a document: past this the screen itself stops working (a list
  /// with no row in view, a blur the phone cannot draw in time).
  rendering('What a screen can hold and draw', '');

  const StandardSource(this.title, this.url);
  final String title;
  final String url;
}

/// The unit a number is in, for the controls that edit it.
enum StandardUnit { pixels, ratio, percent, milliseconds, weight, plain }

/// What one value may be. A rule knows nothing of themes, of the app or of
/// any design language; it only says whether a value is allowed, and which
/// allowed value is nearest to one that is not.
sealed class Rule {
  const Rule({required this.why, required this.source});

  /// Why the limit exists, as one sentence for the person who meets it.
  final String why;
  final StandardSource source;

  /// The allowed value nearest to [asked]; null when it is not a value of
  /// this kind at all.
  Object? settle(Object? asked);

  /// Whether two values of this rule are the same.
  bool same(Object? a, Object? b) => a == b;
}

/// A number between [min] and [max], in steps when [step] is given.
class RangeRule extends Rule {
  const RangeRule(
    this.min,
    this.max, {
    this.step,
    this.unit = StandardUnit.pixels,
    this.also = const [],
    required super.why,
    required super.source,
  });

  final double min;
  final double max;
  final double? step;
  final StandardUnit unit;

  /// Values outside the range that mean something of their own: a radius of
  /// 999 is a pill, whatever the height.
  final List<double> also;

  @override
  double? settle(Object? asked) {
    final n = switch (asked) {
      num() => asked.toDouble(),
      String() => double.tryParse(asked.trim()),
      _ => null,
    };
    if (n == null || n.isNaN) return null;
    if (also.contains(n)) return n;
    final held = n.clamp(min, max).toDouble();
    final s = step;
    if (s == null) return held;
    final snapped = min + ((held - min) / s).round() * s;
    // 0.1 steps leave 0.30000000000000004 behind.
    return double.parse(snapped.clamp(min, max).toStringAsFixed(4));
  }

  @override
  bool same(Object? a, Object? b) =>
      a is num && b is num ? (a - b).abs() < 1e-6 : a == b;
}

/// One of a few named choices.
class ChoiceRule extends Rule {
  const ChoiceRule(this.choices, {required super.why, required super.source});

  final List<String> choices;

  @override
  String? settle(Object? asked) {
    if (asked is! String) return null;
    final wanted = _plain(asked);
    for (final c in choices) {
      if (_plain(c) == wanted) return c;
    }
    return null;
  }

  static String _plain(String s) =>
      s.trim().toLowerCase().replaceAll(RegExp('[-_ ]'), '');
}

class FlagRule extends Rule {
  const FlagRule({required super.why, required super.source});

  @override
  bool? settle(Object? asked) => switch (asked) {
    bool() => asked,
    'true' || 'yes' || 'on' => true,
    'false' || 'no' || 'off' => false,
    _ => null,
  };
}

/// A colour. With [opaque] what shows through is refused: text cannot be
/// judged against a ground nobody knows.
class ColorRule extends Rule {
  const ColorRule({
    this.opaque = true,
    required super.why,
    required super.source,
  });

  final bool opaque;

  @override
  Color? settle(Object? asked) {
    final c = switch (asked) {
      Color() => asked,
      String() => parseHex(asked),
      _ => null,
    };
    if (c == null) return null;
    return opaque && c.a < 1 ? c.withValues(alpha: 1) : c;
  }

  /// `#RGB`, `#RRGGBB` or `#AARRGGBB`.
  static Color? parseHex(String raw) {
    var s = raw.trim().replaceFirst('#', '').replaceFirst('0x', '');
    if (s.length == 3) s = [for (final c in s.split('')) '$c$c'].join();
    if (s.length == 6) s = 'FF$s';
    if (s.length != 8) return null;
    final v = int.tryParse(s, radix: 16);
    return v == null ? null : Color(v);
  }

  static String toHex(Color c) {
    final v = c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();
    return v.startsWith('FF') ? '#${v.substring(2)}' : '#$v';
  }
}

/// An ordered choice out of known things: tabs, panes, sections.
class OrderRule extends Rule {
  const OrderRule(
    this.known, {
    this.min = 1,
    this.max = 99,
    this.required = const [],
    this.open = false,
    required super.why,
    required super.source,
  });

  final List<String> known;
  final int min;
  final int max;

  /// What cannot be left out, however the rest is arranged.
  final List<String> required;

  /// Accepts names it does not know (pages a theme brings itself).
  final bool open;

  @override
  List<String>? settle(Object? asked) {
    if (asked is! List) return null;
    final kept = <String>[];
    for (final e in asked) {
      final name = '$e'.trim();
      if (name.isEmpty || kept.contains(name)) continue;
      if (open || known.contains(name)) kept.add(name);
    }
    for (final r in required) {
      if (!kept.contains(r)) kept.add(r);
    }
    for (final k in known) {
      if (kept.length >= min) break;
      if (!kept.contains(k)) kept.add(k);
    }
    // Over the limit the last ones go, but never what is required.
    for (var i = kept.length - 1; i >= 0 && kept.length > max; i--) {
      if (!required.contains(kept[i])) kept.removeAt(i);
    }
    return kept;
  }

  @override
  bool same(Object? a, Object? b) =>
      a is List && b is List && a.length == b.length && a.join('|') == b.join('|');
}
