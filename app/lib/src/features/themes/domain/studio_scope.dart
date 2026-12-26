import 'dart:ui' show Brightness;

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/theme_changes.dart';

/// Where a change of the theme counts.
enum StudioScope {
  all('Everywhere', 'همه‌جا'),
  light('Light', 'روشن', brightness: Brightness.light),
  dark('Dark', 'تیره', brightness: Brightness.dark),
  phone('Phone', 'گوشی', window: WindowKind.phone),
  tablet('Tablet', 'تبلت', window: WindowKind.tablet),
  desktop('Desktop', 'دسکتاپ', window: WindowKind.desktop);

  const StudioScope(this.en, this.fa, {this.brightness, this.window});
  final String en;
  final String fa;
  final Brightness? brightness;
  final WindowKind? window;
  String get label => inLanguage(en, fa);
}
