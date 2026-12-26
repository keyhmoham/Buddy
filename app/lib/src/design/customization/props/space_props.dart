import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// The room between and around things.
abstract final class SpaceProps {
  static const scale = _Space(
    'scale',
    Standards.spaceScale,
    1,
    'All space at once',
    'همه‌ی فاصله‌ها با هم',
  );
  static const density = _Space(
    'density',
    Standards.density,
    0,
    'How close controls stand',
    'فشردگی دکمه‌ها',
  );
  static const page = _Space(
    'page',
    Standards.pageMargin,
    16,
    'Sides of a page',
    'کناره‌های صفحه',
  );
  static const row = _Space(
    'row',
    Standards.pageMargin,
    12,
    'Sides of a row',
    'کناره‌های سطر',
  );
  static const rowGap = _Space(
    'row_gap',
    Standards.gap,
    12,
    'Between picture and name',
    'بین تصویر و نام',
  );
  static const between = _Space(
    'between',
    Standards.gap,
    0,
    'Between the rows of a list',
    'بین سطرهای فهرست',
  );
  static const button = _Space(
    'button',
    Standards.pageMargin,
    18,
    'Sides of a button',
    'کناره‌های دکمه',
  );
  static const field = _Space(
    'field',
    Standards.pageMargin,
    14,
    'Sides of a field',
    'کناره‌های فیلد',
  );

  static const all = <Prop<Object?>>[
    scale, density, page, row, rowGap, between, button, field, //
  ];
}

class _Space extends NumberProp {
  const _Space(
    String name,
    RangeRule rule,
    double standard,
    String en,
    String fa,
  ) : super(
        'space.$name',
        group: PropGroup.space,
        rule: rule,
        standard: standard,
        en: en,
        fa: fa,
      );
}
