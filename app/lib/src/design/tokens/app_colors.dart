import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import 'design_palette.dart';

/// Colours that mean the same everywhere. In a widget ask for the ones of the
/// theme; the numbers are for what is drawn outside of it (a picture, a
/// chart that is exported).
abstract final class AppColors {
  static const primary = DesignPalette.standardAccent;
  static const violet = Color(0xFF8B7BFF);
  static const cyan = Color(0xFF58D7FF);
  static const success = Color(0xFF43D39E);
  static const warning = Color(0xFFFFB648);
  static const danger = Color(0xFFFF6B79);

  static Color cyanOf(BuildContext context) => context.palette.secondaryAccent;
  static Color successOf(BuildContext context) => context.palette.success;
  static Color warningOf(BuildContext context) => context.palette.warning;
  static Color dangerOf(BuildContext context) => context.palette.danger;
  static Color primaryOf(BuildContext context) =>
      Theme.of(context).colorScheme.primary;
}
