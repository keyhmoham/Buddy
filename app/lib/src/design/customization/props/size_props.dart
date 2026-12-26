import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// How large things are.
abstract final class SizeProps {
  static const target = _Size(
    'target',
    Standards.touchTarget,
    44,
    'Round buttons',
    'دکمه‌های گرد',
  );
  static const button = _Size(
    'button',
    Standards.touchTarget,
    44,
    'Height of buttons',
    'ارتفاع دکمه‌ها',
  );
  static const field = _Size(
    'field',
    Standards.touchTarget,
    48,
    'Height of fields',
    'ارتفاع فیلدها',
  );
  static const row = _Size(
    'row',
    RangeRule(
      48,
      96,
      step: 1,
      why: 'A row is a touch target with two lines of text in it.',
      source: StandardSource.touchTarget,
    ),
    64,
    'Height of rows',
    'ارتفاع سطرها',
  );
  static const tabs = _Size(
    'tabs',
    RangeRule(
      32,
      52,
      step: 1,
      why: 'Lower tabs cut their caption when the person makes text larger.',
      source: StandardSource.wcagTarget,
    ),
    36,
    'Height of tabs',
    'ارتفاع زبانه‌ها',
  );
  static const bar = _Size(
    'bar',
    Standards.barHeight,
    48,
    'Height of the top bar',
    'ارتفاع نوار بالا',
  );
  static const navigation = _Size(
    'navigation',
    RangeRule(
      52,
      88,
      step: 1,
      why: 'An icon and its name need this much; more takes a row from the '
          'page.',
      source: StandardSource.touchTarget,
    ),
    64,
    'Height of the navigation',
    'ارتفاع نوار ناوبری',
  );
  static const navigationTab = _Size(
    'navigation_tab',
    RangeRule(
      56,
      96,
      step: 1,
      why: 'Five places have to fit side by side on a phone.',
      source: StandardSource.touchTarget,
    ),
    72,
    'Width of a place in the navigation',
    'عرض هر بخش ناوبری',
  );
  static const avatar = _Size(
    'avatar',
    RangeRule(
      28,
      64,
      step: 1,
      why: 'A face has to be told from another and leave the row its text.',
      source: StandardSource.wcagShapes,
    ),
    44,
    'Pictures in rows',
    'تصویر سطرها',
  );
  static const icons = _Size(
    'icons',
    Standards.iconScale,
    1,
    'All icons at once',
    'همه‌ی آیکن‌ها با هم',
  );
  static const handleWidth = _Size(
    'handle_width',
    RangeRule(
      24,
      64,
      step: 1,
      why: 'A handle is seen, not read.',
      source: StandardSource.wcagShapes,
    ),
    36,
    'Width of the handle of a sheet',
    'عرض دستگیره‌ی برگه',
  );

  static const all = <Prop<Object?>>[
    target, button, field, row, tabs, bar, navigation, navigationTab, //
    avatar, icons, handleWidth,
  ];
}

class _Size extends NumberProp {
  const _Size(
    String name,
    RangeRule rule,
    double standard,
    String en,
    String fa,
  ) : super(
        'size.$name',
        group: PropGroup.size,
        rule: rule,
        standard: standard,
        en: en,
        fa: fa,
      );
}
