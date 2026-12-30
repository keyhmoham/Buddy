import 'dart:ui';

import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/design/standards/contrast.dart';
import 'package:tooti/src/design/tokens/avatar_colors.dart';

/// An avatar without a picture is a letter on its own colours.
void main() {
  test('a white letter can be read on every pair of colours', () {
    for (final (from, to) in AvatarColors.all) {
      for (final t in [.25, .5, .75]) {
        final behind = Color.lerp(from, to, t)!;
        expect(contrastRatio(const Color(0xFFFFFFFF), behind), greaterThanOrEqualTo(3), reason: '$from to $to at $t');
      }
      // A flat theme uses the first colour alone.
      expect(contrastRatio(const Color(0xFFFFFFFF), from), greaterThanOrEqualTo(3), reason: '$from');
    }
  });

  test('a name keeps its colours, however it is written', () {
    for (final other in ['@Sara', 'sara', ' SARA ', '#sara']) {
      expect(AvatarColors.of(other), AvatarColors.of('Sara'));
    }
  });

  test('a list of people is not one colour', () {
    final names = [
      'Sara',
      'Ali',
      'Dana',
      'Reza',
      'Mina',
      'Omid',
      'Neda',
      'Kian',
      'Project team',
      'Decillion',
      'سارا',
      'علی',
      'مینا',
      'امید',
    ];
    expect({for (final n in names) AvatarColors.of(n)}.length, greaterThan(6));
  });
}
