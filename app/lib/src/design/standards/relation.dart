import 'dart:math' as math;
import 'dart:ui';

import 'contrast.dart';
import 'rule.dart';

/// A rule between several values: each may be allowed alone and still not
/// work beside the others.
sealed class Relation {
  const Relation({required this.why, required this.source});
  final String why;
  final StandardSource source;

  /// The names of the values it reads.
  Iterable<String> get reads;

  /// What has to change in [values] for the relation to hold: nothing when it
  /// already does. A value that is not there is not judged.
  Map<String, Object?> repair(Map<String, Object?> values);
}

/// Values that grow from the first to the last: the sizes of text, the steps
/// of space. A later one is raised to the one before it.
class Ascending extends Relation {
  const Ascending(
    this.names, {
    this.by = 0,
    required super.why,
    required super.source,
  });

  final List<String> names;

  /// How much larger each has to be at least.
  final double by;

  @override
  Iterable<String> get reads => names;

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final out = <String, Object?>{};
    double? before;
    for (final name in names) {
      final v = values[name];
      if (v is! num) continue;
      var d = v.toDouble();
      if (before != null && d < before + by - 1e-6) {
        d = before + by;
        out[name] = d;
      }
      before = d;
    }
    return out;
  }
}

/// A box inside another is not rounder than the one around it: its corners
/// would stand out of the outer ones.
class NestedCorners extends Relation {
  const NestedCorners(
    this.outer,
    this.inner, {
    required super.why,
    required super.source,
  });

  final String outer;
  final String inner;

  @override
  Iterable<String> get reads => [outer, inner];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final o = values[outer], i = values[inner];
    if (o is! num || i is! num || i <= o) return const {};
    return {inner: o.toDouble()};
  }
}

/// [ink] can be told from [ground]. The ink is moved towards the readable
/// side until it can; the ground is the designer's.
class Contrast extends Relation {
  const Contrast(
    this.ink,
    this.ground, {
    required this.ratio,
    this.ratioFrom,
    required super.why,
    required super.source,
  });

  final String ink;
  final String ground;
  final double ratio;

  /// The value that holds a stricter ratio, when the designer asked for one.
  final String? ratioFrom;

  @override
  Iterable<String> get reads => [ink, ground, ?ratioFrom];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final i = values[ink], g = values[ground];
    if (i is! Color || g is! Color) return const {};
    final asked = ratioFrom == null ? null : values[ratioFrom];
    final min = asked is num ? math.max(asked.toDouble(), ratio) : ratio;
    final ok = readableOn(g, i, min);
    return ok == i ? const {} : {ink: ok};
  }
}

/// [part] is not larger than [whole]: a control inside a bar.
class FitsIn extends Relation {
  const FitsIn(
    this.part,
    this.whole, {
    this.margin = 0,
    required super.why,
    required super.source,
  });

  final String part;
  final String whole;
  final double margin;

  @override
  Iterable<String> get reads => [part, whole];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final p = values[part], w = values[whole];
    if (p is! num || w is! num || p + margin <= w) return const {};
    return {whole: p.toDouble() + margin};
  }
}
