import 'package:buddy/src/features/tools/ui_kit/values.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('ticks cover an ordinary range', () {
    final t = niceTicks(0, 9);
    expect(t.first, lessThanOrEqualTo(0));
    expect(t.last, greaterThanOrEqualTo(9));
  });

  test('a reversed range reads as the same axis', () {
    expect(niceTicks(10, 1), niceTicks(1, 10));
  });

  test('ranges with nothing to round never throw or run away', () {
    for (final r in [
      [1e308, -1e308],
      [double.nan, 1.0],
      [1e16, 1e16 + 2],
      [5.0, 5.0],
      [0.0, 0.0],
      [-1e-300, 1e-300],
    ]) {
      final t = niceTicks(r[0], r[1]);
      expect(t.length, inInclusiveRange(2, 64), reason: '$r');
      expect(t.every((v) => v.isFinite), isTrue, reason: '$r');
    }
  });
}
