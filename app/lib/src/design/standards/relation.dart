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

/// A relation that holds a contrast: at least [ratio], or what the value
/// [ratioFrom] asks for when that is more.
sealed class _ContrastRelation extends Relation {
  const _ContrastRelation({
    required this.ratio,
    this.ratioFrom,
    required super.why,
    required super.source,
  });

  final double ratio;
  final String? ratioFrom;

  double _least(Map<String, Object?> values) => switch (values[ratioFrom]) {
    final num asked => math.max(asked.toDouble(), ratio),
    _ => ratio,
  };
}

/// Some ink can be read on [ground]. A ground halfway between light and dark
/// takes no ink at a high contrast, so it is moved to the side it is nearer
/// to; and when it has to share its ink with the ground [like], to that one.
class Ground extends _ContrastRelation {
  const Ground(
    this.ground, {
    this.like,
    required super.ratio,
    super.ratioFrom,
    required super.why,
    required super.source,
  });

  final String ground;
  final String? like;

  @override
  Iterable<String> get reads => [ground, ?like, ?ratioFrom];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final g = values[ground];
    if (g is! Color) return const {};
    final other = values[like];
    final ink = bestInkOn([if (other is Color) other else g]);
    final to = other is Color
        ? other
        : Color.fromARGB(
            255,
            255 - (ink.r * 255).round(),
            255 - (ink.g * 255).round(),
            255 - (ink.b * 255).round(),
          );
    final min = _least(values);
    final ok = firstShade(g, to, (c) => contrastRatio(ink, c) >= min);
    return ok == g ? const {} : {ground: ok};
  }
}

/// [ink] can be told from each of [grounds]. The ink is moved towards the
/// readable side until it can; the grounds are the designer's.
class Contrast extends _ContrastRelation {
  const Contrast(
    this.ink,
    this.grounds, {
    required super.ratio,
    super.ratioFrom,
    required super.why,
    required super.source,
  });

  final String ink;
  final List<String> grounds;

  @override
  Iterable<String> get reads => [ink, ...grounds, ?ratioFrom];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    final i = values[ink];
    final on = [for (final g in grounds) ?(values[g] as Color?)];
    if (i is! Color || on.isEmpty) return const {};
    final ok = readableOnAll(on, i, _least(values));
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

/// What stands beside a text leaves it its place in the narrowest window. Each
/// may be wide alone; together they give up what is over their least, all by
/// the same part.
class LeavesRoom extends Relation {
  const LeavesRoom(
    this.takes, {
    this.fixed = const [],
    this.scale,
    required this.most,
    required super.why,
    required super.source,
  });

  /// The spaces beside the text: how often each stands there and the least it
  /// may be.
  final Map<String, ({int times, double least})> takes;

  /// What stands there too and keeps its size.
  final List<String> fixed;

  /// The value that all of [takes] are drawn times.
  final String? scale;

  /// The width all of it may take.
  final double most;

  @override
  Iterable<String> get reads => [...takes.keys, ...fixed, ?scale];

  @override
  Map<String, Object?> repair(Map<String, Object?> values) {
    double of(String? name, double or) => switch (values[name]) {
      final num v => v.toDouble(),
      _ => or,
    };
    final by = of(scale, 1);
    var least = 0.0, over = 0.0;
    for (final MapEntry(key: name, value: t) in takes.entries) {
      least += t.least * t.times * by;
      over += math.max(0, of(name, t.least) - t.least) * t.times * by;
    }
    final room =
        most - least - fixed.fold<double>(0, (sum, f) => sum + of(f, 0));
    if (over <= math.max(0, room) + 1e-6) return const {};
    final part = math.max(0, room) / over;
    return {
      for (final MapEntry(key: name, value: t) in takes.entries)
        if (of(name, t.least) > t.least)
          name: t.least + (of(name, t.least) - t.least) * part,
    };
  }
}
