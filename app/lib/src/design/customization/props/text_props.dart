import '../../standards/rule.dart';
import '../../standards/standards.dart';
import '../prop.dart';

/// The fonts that come with the app, and the device's own.
enum AppFont {
  vazirmatn('Vazirmatn'),
  mono('IBMPlexMono'),
  serif('serif'),
  device(null);

  const AppFont(this.family);
  final String? family;
}

/// How letters look: the font, six sizes, their lines and weights.
abstract final class TextProps {
  static final font = ChoiceProp<AppFont>(
    'text.font',
    group: PropGroup.text,
    values: AppFont.values,
    standard: AppFont.vazirmatn,
    why: 'These fonts are in the app, so they never have to be loaded.',
    source: _platform,
    en: 'Font',
    fa: 'قلم',
    names: _fonts,
  );
  static final numberFont = ChoiceProp<AppFont>(
    'text.number_font',
    group: PropGroup.text,
    values: AppFont.values,
    standard: AppFont.vazirmatn,
    why: 'These fonts are in the app, so they never have to be loaded.',
    source: _platform,
    en: 'Font of numbers and times',
    fa: 'قلم اعداد و زمان',
    names: _fonts,
  );

  static const title = _Text(
    'title',
    Standards.titleText,
    24,
    'Title of a tab',
    'عنوان زبانه',
  );
  static const heading = _Text(
    'heading',
    Standards.headingText,
    20,
    'Title of a page or sheet',
    'عنوان صفحه',
  );
  static const lead = _Text(
    'lead',
    Standards.leadText,
    16,
    'Names at the top',
    'نام بالای صفحه',
  );
  static const body = _Text(
    'body',
    Standards.readingText,
    15,
    'Messages and rows',
    'پیام‌ها و سطرها',
  );
  static const label = _Text(
    'label',
    Standards.labelText,
    13,
    'Second lines and buttons',
    'خط دوم و دکمه‌ها',
  );
  static const small = _Text(
    'small',
    Standards.smallText,
    12,
    'Times and badges',
    'زمان و نشان‌ها',
  );

  static const readingLine = _Text(
    'line_reading',
    Standards.readingLineHeight,
    1.45,
    'Line height of running text',
    'فاصله‌ی خط‌های متن',
  );
  static const longLine = _Text(
    'line_long',
    Standards.readingLineHeight,
    1.75,
    'Line height of long answers',
    'فاصله‌ی خط در پاسخ‌های بلند',
  );
  static const rowLine = _Text(
    'line_row',
    Standards.readingLineHeight,
    1.55,
    'Line height in rows',
    'فاصله‌ی خط در سطرها',
  );
  static const headingLine = _Text(
    'line_heading',
    Standards.headingLineHeight,
    1.25,
    'Line height of titles',
    'فاصله‌ی خط عنوان‌ها',
  );

  static const titleWeight = _Text(
    'weight_title',
    Standards.strongWeight,
    700,
    'Weight of titles',
    'ضخامت عنوان',
  );
  static const strongWeight = _Text(
    'weight_strong',
    Standards.strongWeight,
    600,
    'Weight of names and buttons',
    'ضخامت نام و دکمه',
  );
  static const mediumWeight = _Text(
    'weight_medium',
    Standards.textWeight,
    500,
    'Weight of tabs and chips',
    'ضخامت زبانه‌ها',
  );

  static const titleSpacing = _Text(
    'spacing_title',
    Standards.letterSpacing,
    0,
    'Space between letters of titles',
    'فاصله‌ی حروف عنوان',
  );
  static const textSpacing = _Text(
    'spacing_text',
    Standards.letterSpacing,
    0,
    'Space between letters of text',
    'فاصله‌ی حروف متن',
  );

  /// From the largest to the smallest.
  static const sizes = <NumberProp>[title, heading, lead, body, label, small];

  static final all = <Prop<Object?>>[
    font, numberFont, ...sizes, readingLine, longLine, rowLine,
    headingLine, //
    titleWeight, strongWeight, mediumWeight, titleSpacing, textSpacing,
  ];

  static const _platform = StandardSource.platformText;
  static const _fonts = {
    AppFont.vazirmatn: ('Vazirmatn', 'وزیرمتن'),
    AppFont.mono: ('IBM Plex Mono', 'IBM Plex Mono'),
    AppFont.serif: ('Serif', 'سریف'),
    AppFont.device: ('Font of the device', 'قلم دستگاه'),
  };
}

class _Text extends NumberProp {
  const _Text(
    String name,
    RangeRule rule,
    double standard,
    String en,
    String fa,
  ) : super(
        'text.$name',
        group: PropGroup.text,
        rule: rule,
        standard: standard,
        en: en,
        fa: fa,
      );
}
