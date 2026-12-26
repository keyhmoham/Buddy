import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// How a corner is cut.
enum CornerStyle { round, smooth, cut }

/// The corners and edges of everything that has some.
abstract final class ShapeProps {
  static final corners = ChoiceProp<CornerStyle>(
    'shape.corners',
    group: PropGroup.shape,
    values: CornerStyle.values,
    standard: CornerStyle.round,
    why: 'One kind of corner in the whole app reads as one family.',
    source: StandardSource.rendering,
    en: 'Kind of corner',
    fa: 'نوع گوشه',
    names: const {
      CornerStyle.round: ('Round', 'گرد'),
      CornerStyle.smooth: ('Smooth', 'نرم'),
      CornerStyle.cut: ('Cut', 'بریده'),
    },
  );

  static const card = _Corner('card', 28, 'Panels and large cards', 'پنل‌ها و کارت‌های بزرگ');
  static const inner = _Corner('inner', 20, 'Cards of rows', 'کارت‌های سطرها');
  static const control = _Corner('control', 16, 'Boxes inside a card', 'جعبه‌های داخل کارت');
  static const small = _Corner('small', 12, 'Smallest boxes', 'کوچک‌ترین جعبه‌ها');
  static const button = _Corner('button', 999, 'Buttons', 'دکمه‌ها');
  static const chip = _Corner('chip', 999, 'Chips', 'چیپ‌ها');
  static const tabs = _Corner('tabs', 999, 'Tab bars', 'نوار زبانه‌ها');
  static const bar = _Corner('bar', 999, 'Floating bars', 'نوارهای شناور');
  static const field = _Corner('field', 16, 'Fields', 'فیلدها');
  static const menu = _Corner('menu', 20, 'Menus', 'منوها');
  static const dialog = _Corner('dialog', 28, 'Dialogs', 'پنجره‌ها');
  static const sheet = _Corner('sheet', 28, 'Sheets', 'برگه‌ها');
  static const fab = _Corner('fab', 16, 'Floating button', 'دکمه‌ی شناور');
  static const fabSmall = _Corner('fab_small', 12, 'Small floating button', 'دکمه‌ی شناور کوچک');
  static const bubble = _Corner('bubble', 18, 'Messages', 'پیام‌ها');
  static const bubbleNear = _Corner('bubble_near', 6, 'Messages, on the side of the sender', 'پیام‌ها، سمت فرستنده');

  static const avatar = _Share('avatar', .32, 'Avatars', 'آواتارها');
  static const iconTile = _Share('icon_tile', .32, 'Tiles behind icons', 'کاشی پشت آیکن');

  static const cardLine = _Line('line_card', 0, 'Edge of cards', 'لبه‌ی کارت');
  static const buttonLine = _Line('line_button', 0, 'Edge of buttons', 'لبه‌ی دکمه');
  static const fieldLine = _Line('line_field', 0, 'Edge of fields', 'لبه‌ی فیلد');
  static const chipLine = _Line('line_chip', 1, 'Edge of chips', 'لبه‌ی چیپ');
  static const floatLine = _Line('line_float', 0, 'Edge of what floats', 'لبه‌ی شناورها');
  static const focusLine = _Line('line_focus', 1.5, 'Edge of the field in use', 'لبه‌ی فیلد فعال');

  static final all = <Prop<Object?>>[
    corners, card, inner, control, small, button, chip, tabs, bar, field, //
    menu, dialog, sheet, fab, fabSmall, bubble, bubbleNear, avatar,
    iconTile, cardLine, buttonLine, fieldLine, chipLine, floatLine, focusLine,
  ];
}

class _Corner extends NumberProp {
  const _Corner(String name, double standard, String en, String fa)
    : super(
        'shape.$name',
        group: PropGroup.shape,
        rule: Standards.corner,
        standard: standard,
        en: en,
        fa: fa,
      );
}

/// A corner as a share of the side: .5 is a circle at every size.
class _Share extends NumberProp {
  const _Share(String name, double standard, String en, String fa)
    : super(
        'shape.$name',
        group: PropGroup.shape,
        rule: Standards.cornerShare,
        standard: standard,
        en: en,
        fa: fa,
      );
}

class _Line extends NumberProp {
  const _Line(String name, double standard, String en, String fa)
    : super(
        'shape.$name',
        group: PropGroup.shape,
        rule: Standards.line,
        standard: standard,
        en: en,
        fa: fa,
      );
}
