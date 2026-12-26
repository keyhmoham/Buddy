import 'package:buddy/src/design/standards/contrast.dart';
import 'package:buddy/src/design/standards/guard.dart';
import 'package:buddy/src/design/standards/relation.dart';
import 'package:buddy/src/design/standards/rule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

const _why = 'because';
const _source = StandardSource.rendering;

/// Names no app has: the rules know nothing about the design they guard.
Guard _guard({List<Relation> relations = const []}) => Guard(
  ruleOf: (name) => const {
    'big': RangeRule(10, 20, step: .5, why: _why, source: _source),
    'small': RangeRule(4, 40, why: _why, source: _source),
    'round': RangeRule(0, 48, also: [999], why: _why, source: _source),
    'kind': ChoiceRule(['one', 'twoWays'], why: _why, source: _source),
    'on': FlagRule(why: _why, source: _source),
    'ink': ColorRule(why: _why, source: _source),
    'veil': ColorRule(opaque: false, why: _why, source: _source),
    'order': OrderRule(
      ['a', 'b', 'c'],
      min: 2,
      max: 3,
      required: ['c'],
      why: _why,
      source: _source,
    ),
  }[name],
  relations: relations,
);

void main() {
  group('a value on its own', () {
    Object? settled(String name, Object? asked) =>
        _guard().settle({name: asked}).values[name];

    test('a number is held in its range and on its steps', () {
      expect(settled('big', 15), 15);
      expect(settled('big', 3), 10);
      expect(settled('big', 99), 20);
      expect(settled('big', 15.3), 15.5);
      expect(settled('big', '12'), 12);
      expect(settled('big', double.infinity), 20);
    });

    test('a value with a meaning of its own may lie outside the range', () {
      expect(settled('round', 999), 999);
      expect(settled('round', 200), 48);
    });

    test('a choice is found in any spelling, and none is made up', () {
      expect(settled('kind', 'two-ways'), 'twoWays');
      expect(settled('kind', 'TWO_WAYS'), 'twoWays');
      expect(settled('kind', 'three'), isNull);
    });

    test('a flag, a colour, and a colour that may let light through', () {
      expect(settled('on', 'yes'), isTrue);
      expect(settled('on', 3), isNull);
      expect(settled('ink', '#80102030'), const Color(0xFF102030));
      expect(settled('veil', '#80102030'), const Color(0x80102030));
      expect(settled('ink', '#abc'), const Color(0xFFAABBCC));
      expect(settled('ink', 'red'), isNull);
    });

    test('an order keeps what has to be there and what it has room for', () {
      expect(settled('order', ['b', 'c']), ['b', 'c']);
      expect(settled('order', ['b']), ['b', 'c']);
      expect(settled('order', ['a', 'a', 'zz']), ['a', 'c']);
      expect(settled('order', 'a'), isNull);
    });

    test('settling what is settled changes nothing', () {
      for (final (name, asked) in <(String, Object)>[
        ('big', 15.3),
        ('small', 1000),
        ('round', 60),
        ('kind', 'two ways'),
        ('ink', '#80102030'),
        ('order', ['b']),
      ]) {
        final once = _guard().settle({name: asked}).values;
        final twice = _guard().settle(once);
        expect(twice.values, once, reason: name);
        expect(twice.findings, isEmpty, reason: name);
      }
    });
  });

  group('what it says about a value', () {
    test('nothing about one that is allowed, however it is written', () {
      final all = _guard().settle({
        'big': '12',
        'kind': 'two_ways',
        'on': 'off',
        'ink': '#102030',
        'order': ['c', 'a'],
      });
      expect(all.findings, isEmpty);
    });

    test('what was asked, what it became, and why', () {
      final f = _guard().settle({'big': 99}).findings.single;
      expect((f.name, f.asked, f.used, f.why), ('big', 99, 20.0, _why));
    });

    test('a name nobody knows and a value of another kind are left out', () {
      final all = _guard().settle({'colour': 1, 'big': 'wide'});
      expect(all.values, isEmpty);
      expect([for (final f in all.findings) f.used], [null, null]);
    });
  });

  group('values beside each other', () {
    Map<String, Object?> related(Relation r, Map<String, Object?> values) =>
        _guard(relations: [r]).relate(values).values;

    test('a later step is not smaller than the one before', () {
      const r = Ascending(['a', 'b', 'c'], why: _why, source: _source);
      expect(related(r, {'a': 12.0, 'b': 10.0, 'c': 11.0}), {
        'a': 12.0,
        'b': 12.0,
        'c': 12.0,
      });
      expect(related(r, {'a': 1.0, 'c': 3.0}), {'a': 1.0, 'c': 3.0});
    });

    test('an inner corner is not rounder than the outer one', () {
      const r = NestedCorners('out', 'in', why: _why, source: _source);
      expect(related(r, {'out': 8.0, 'in': 20.0})['in'], 8);
      expect(related(r, {'out': 8.0, 'in': 2.0})['in'], 2);
    });

    test('a bar grows to hold its part', () {
      const r = FitsIn('part', 'whole', why: _why, source: _source);
      expect(related(r, {'part': 50.0, 'whole': 40.0})['whole'], 50);
    });

    test('ink is moved until it reads, on any ground', () {
      const r = Contrast('ink', ['ground'], ratio: 4.5, why: _why, source: _source);
      for (var v = 0; v < 256; v += 15) {
        for (var h = 0; h < 360; h += 45) {
          final ground = Color.fromARGB(255, v, v, v);
          final ink = HSVColor.fromAHSV(1, h.toDouble(), .8, .6).toColor();
          final out = related(r, {'ink': ink, 'ground': ground});
          expect(out['ground'], ground);
          expect(
            contrastRatio(out['ink']! as Color, ground),
            greaterThanOrEqualTo(4.49),
            reason: '$ink on $ground',
          );
        }
      }
    });

    test('grounds that share their ink end up on one side', () {
      const min = 7.0;
      const relations = <Relation>[
        Ground('card', ratio: min, why: _why, source: _source),
        Ground('page', like: 'card', ratio: min, why: _why, source: _source),
        Contrast('ink', ['page', 'card'], ratio: min, why: _why, source: _source),
      ];
      for (final card in [0, 90, 118, 150, 255]) {
        for (final page in [0, 90, 118, 150, 255]) {
          final out = _guard(relations: relations).relate({
            'card': Color.fromARGB(255, card, card, card),
            'page': Color.fromARGB(255, page, page, page),
            'ink': const Color(0xFF777777),
          }).values;
          for (final ground in ['card', 'page']) {
            expect(
              contrastRatio(out['ink']! as Color, out[ground]! as Color),
              greaterThanOrEqualTo(min - .01),
              reason: '$ground of $page and $card',
            );
          }
        }
      }
    });

    test('a designer can ask for more contrast, never for less', () {
      const r = Contrast(
        'ink',
        ['ground'],
        ratio: 4.5,
        ratioFrom: 'ratio',
        why: _why,
        source: _source,
      );
      Color ink(double ratio) =>
          related(r, {
                'ink': const Color(0xFF999999),
                'ground': Colors.white,
                'ratio': ratio,
              })['ink']!
              as Color;
      expect(contrastRatio(ink(7), Colors.white), greaterThanOrEqualTo(6.99));
      expect(contrastRatio(ink(1), Colors.white), greaterThanOrEqualTo(4.49));
    });
  });
}
