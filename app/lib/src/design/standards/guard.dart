import 'relation.dart';
import 'rule.dart';

/// One place where a value was not kept as asked.
class Finding {
  const Finding({
    required this.name,
    required this.asked,
    required this.used,
    required this.why,
    required this.source,
  });

  final String name;
  final Object? asked;

  /// What stands instead; null when the value was not understood and the
  /// default stays.
  final Object? used;
  final String why;
  final StandardSource source;

  @override
  String toString() => '$name: $asked became $used. $why (${source.title})';
}

class Guarded {
  const Guarded(this.values, this.findings);
  final Map<String, Object?> values;
  final List<Finding> findings;
}

/// Holds a set of named values to rules. It knows neither what the names mean
/// nor who chose the values, so it judges every design the same way.
class Guard {
  const Guard({required this.ruleOf, this.relations = const []});

  /// The rule of a value, or null for a name nobody knows.
  final Rule? Function(String name) ruleOf;
  final List<Relation> relations;

  /// Settles each of [asked] by its own rule. What has no rule, or is no value
  /// of its kind, is left out and reported.
  Guarded settle(Map<String, Object?> asked) {
    final out = <String, Object?>{}, findings = <Finding>[];
    for (final MapEntry(key: name, value: raw) in asked.entries) {
      final rule = ruleOf(name);
      if (rule == null) {
        findings.add(
          Finding(
            name: name,
            asked: raw,
            used: null,
            why: 'There is no value of this name.',
            source: StandardSource.rendering,
          ),
        );
        continue;
      }
      final used = rule.settle(raw);
      if (used == null || !_kept(rule, raw, used)) {
        findings.add(
          Finding(
            name: name,
            asked: raw,
            used: used,
            why: rule.why,
            source: rule.source,
          ),
        );
      }
      if (used != null) out[name] = used;
    }
    return Guarded(out, findings);
  }

  static bool _kept(Rule rule, Object? raw, Object used) => switch (rule) {
    RangeRule() => rule.same(raw is String ? double.tryParse(raw) : raw, used),
    ColorRule() => (raw is String ? ColorRule.parseHex(raw) : raw) == used,
    // Another spelling of the same choice is the same choice.
    ChoiceRule() || FlagRule() => true,
    OrderRule() => rule.same(raw, used),
  };

  /// Repairs [values], which already keep their own rules, until they also
  /// work together.
  Guarded relate(Map<String, Object?> values) {
    final out = {...values}, findings = <Finding>[];
    for (final r in relations) {
      for (final MapEntry(key: name, value: used) in r.repair(out).entries) {
        findings.add(
          Finding(
            name: name,
            asked: out[name],
            used: used,
            why: r.why,
            source: r.source,
          ),
        );
        out[name] = used;
      }
    }
    return Guarded(out, findings);
  }
}
