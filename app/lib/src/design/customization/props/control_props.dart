import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// What the main button is filled with.
enum ButtonTone { accent, soft, ink }

/// How the second button of a pair stands back.
enum QuietButton { soft, outlined, plain }

enum FieldLook { filled, outlined, underlined }

enum TabsLook { pill, separate, underline }

/// What a press looks like.
enum PressLook { ripple, fade, none }

/// How buttons, fields, tabs and switches look and answer.
abstract final class ControlProps {
  static final button = ChoiceProp<ButtonTone>(
    'control.button',
    group: PropGroup.controls,
    values: ButtonTone.values,
    standard: ButtonTone.accent,
    why: 'One button of a page leads, and all pages mark it the same way.',
    source: StandardSource.wcagShapes,
    en: 'Main button',
    fa: 'دکمه‌ی اصلی',
    names: _tones,
  );
  static final quietButton = ChoiceProp<QuietButton>(
    'control.quiet_button',
    group: PropGroup.controls,
    values: QuietButton.values,
    standard: QuietButton.soft,
    why: 'The second choice is seen as a button and still stands back.',
    source: StandardSource.wcagShapes,
    en: 'Second button',
    fa: 'دکمه‌ی دوم',
    names: const {
      QuietButton.soft: ('Tinted', 'رنگ ملایم'),
      QuietButton.outlined: ('Outlined', 'خط دور'),
      QuietButton.plain: ('Only text', 'فقط نوشته'),
    },
  );
  static final fab = ChoiceProp<ButtonTone>(
    'control.fab',
    group: PropGroup.controls,
    values: ButtonTone.values,
    standard: ButtonTone.soft,
    why: 'A floating button must be told from the page that moves under it.',
    source: StandardSource.wcagShapes,
    en: 'Floating button',
    fa: 'دکمه‌ی شناور',
    names: _tones,
  );
  static final field = ChoiceProp<FieldLook>(
    'control.field',
    group: PropGroup.controls,
    values: FieldLook.values,
    standard: FieldLook.filled,
    why: 'A field is seen as a place to write before it is touched.',
    source: StandardSource.wcagShapes,
    en: 'Fields',
    fa: 'فیلدها',
    names: const {
      FieldLook.filled: ('Filled', 'توپر'),
      FieldLook.outlined: ('Outlined', 'خط دور'),
      FieldLook.underlined: ('Underlined', 'خط زیر'),
    },
  );
  static final tabs = ChoiceProp<TabsLook>(
    'control.tabs',
    group: PropGroup.controls,
    values: TabsLook.values,
    standard: TabsLook.pill,
    why: 'What is chosen is marked by more than its colour.',
    source: StandardSource.wcagShapes,
    en: 'Tabs',
    fa: 'زبانه‌ها',
    names: const {
      TabsLook.pill: ('In one bar', 'در یک نوار'),
      TabsLook.separate: ('On the page', 'روی صفحه'),
      TabsLook.underline: ('Underlined', 'خط زیر'),
    },
  );
  static final press = ChoiceProp<PressLook>(
    'control.press',
    group: PropGroup.controls,
    values: PressLook.values,
    standard: PressLook.ripple,
    why: 'Everything that can be pressed answers in one way.',
    source: StandardSource.motionLength,
    en: 'Answer to a press',
    fa: 'پاسخ به لمس',
    names: const {
      PressLook.ripple: ('Ripple', 'موج'),
      PressLook.fade: ('Fade', 'محو'),
      PressLook.none: ('None', 'هیچ'),
    },
  );
  static const hover = NumberProp(
    'control.hover',
    group: PropGroup.controls,
    rule: RangeRule(
      .04,
      .3,
      step: .01,
      unit: StandardUnit.percent,
      why:
          'Weaker, nobody sees where the pointer is; stronger, it reads as '
          'chosen.',
      source: StandardSource.wcagFocus,
    ),
    standard: .08,
    en: 'Strength of hover and press',
    fa: 'شدت اشاره و لمس',
  );
  static const disabled = NumberProp(
    'control.disabled',
    group: PropGroup.controls,
    rule: Standards.waiting,
    standard: .38,
    en: 'What cannot be pressed',
    fa: 'دکمه‌ی غیرفعال',
  );

  static final all = <Prop<Object?>>[
    button, quietButton, fab, field, tabs, press, hover, disabled, //
  ];

  static const _tones = {
    ButtonTone.accent: ('In the accent', 'رنگ اصلی'),
    ButtonTone.soft: ('Tinted', 'رنگ ملایم'),
    ButtonTone.ink: ('In the colour of text', 'رنگ نوشته'),
  };
}
