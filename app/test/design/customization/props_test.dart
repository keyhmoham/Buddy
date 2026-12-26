import 'dart:convert';
import 'dart:io';

import 'package:buddy/src/design/customization/props/props.dart';
import 'package:buddy/src/design/customization/theme_resolver.dart';
import 'package:buddy/src/design/standards/rule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('every prop has its own path, in the group it is listed under', () {
    expect(Props.byPath, hasLength(Props.all.length));
    for (final p in Props.all) {
      expect(p.path, matches(r'^[a-z]+(\.[a-z_]+)+$'));
      expect(p.path, startsWith('${p.group.name}.'.replaceFirst('controls', 'control')));
      expect(p.en, isNotEmpty, reason: p.path);
      expect(p.fa, isNotEmpty, reason: p.path);
    }
    for (final g in PropGroup.values) {
      expect(Props.of(g), isNotEmpty, reason: g.name);
    }
  });

  test('every rule says why, and where it comes from', () {
    for (final p in Props.all) {
      expect(p.rule.why, endsWith('.'), reason: p.path);
      final source = p.rule.source;
      expect(source.title, isNotEmpty);
      if (source != StandardSource.rendering) {
        expect(Uri.parse(source.url).scheme, 'https', reason: p.path);
      }
    }
  });

  test('the design of the app keeps its own rules', () {
    for (final p in Props.all) {
      for (final b in Brightness.values) {
        final standard = p.standardIn(b);
        if (standard == null) continue; // drawn by the palette
        final written = _written(p, standard);
        final guarded = Props.guard.settle({p.path: written});
        expect(guarded.findings, isEmpty, reason: p.path);
        expect(p.read(guarded.values[p.path]!), standard, reason: p.path);
      }
    }
    for (final b in Brightness.values) {
      expect(ThemeResolver.standard(b).findings, isEmpty);
    }
  });

  test('a value survives being written into a file and read again', () {
    final samples = <Prop<Object?>, Object>{
      ShapeProps.card: 12.5,
      ColorProps.barrier: const Color(0x80112233),
      ColorProps.ink: const Color(0xFF112233),
      ChatProps.tail: true,
      ControlProps.tabs: TabsLook.underline,
      LayoutProps.homeTabs: ['home.you', 'home.chats'],
    };
    for (final MapEntry(key: p, :value) in samples.entries) {
      final file = jsonDecode(jsonEncode({p.path: _written(p, value)})) as Map;
      final read = Props.guard.settle(Map<String, Object?>.from(file));
      expect(read.findings, isEmpty, reason: p.path);
      expect(p.read(read.values[p.path]!), value, reason: p.path);
    }
  });

  test('the docs list every prop', () {
    final docs = File('../docs/theming.md').readAsStringSync();
    expect([
      for (final p in Props.all)
        if (!docs.contains('| `${p.path}` | ${p.en} |')) p.path,
    ], isEmpty);
  });

  test('every choice has a name for people', () {
    for (final p in Props.all.whereType<ChoiceProp<Enum>>()) {
      for (final v in p.values) {
        expect(p.names.keys, contains(v), reason: '${p.path} ${v.name}');
      }
    }
  });
}

/// `write` of a prop whose type is only known at run time.
Object? _written(Prop<Object?> p, Object value) => switch (p) {
  NumberProp() => p.write(value as double),
  FlagProp() => p.write(value as bool),
  ColorProp() => p.write(value as Color),
  ChoiceProp() => (value as Enum).name,
  OrderProp() => p.write(value as List<String>),
};
