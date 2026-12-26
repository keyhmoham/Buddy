import 'package:flutter/material.dart';

import '../customization/prop.dart';
import '../customization/props/color_props.dart';
import '../theme/style_context.dart';
import 'app_colors.dart';
import 'design_palette.dart';
import 'theme_surface.dart';

export '../customization/props/color_props.dart' show ColorProps;

/// Colours by what they mark.
abstract final class ThemeRoles {
  /// The accent of one place of the app.
  static Color partAccent(BuildContext context, ColorProp part) =>
      context.style.accentOf(part);

  /// The colour of names and marks. One for everybody: many colours at once
  /// say nothing.
  static Color identity(BuildContext context, String key) =>
      partAccent(context, ColorProps.identity);

  /// The colour of a state, from the word a service uses for it.
  static Color status(BuildContext context, String status) {
    final s = status.toLowerCase();
    bool any(List<String> words) => words.any(s.contains);
    if (any(const ['error', 'fail', 'danger', 'offline', 'dead'])) {
      return AppColors.dangerOf(context);
    }
    if (any(const ['warn', 'pending', 'busy'])) {
      return AppColors.warningOf(context);
    }
    if (any(const ['ok', 'ready', 'live', 'success', 'online', 'active'])) {
      return AppColors.successOf(context);
    }
    return Theme.of(context).colorScheme.primary;
  }

  /// Behind what is chosen, and the text on it.
  static Color selectedFill(BuildContext context) => context.palette.soft;
  static Color selectedInk(BuildContext context) => context.palette.onSoft;

  /// Behind an icon that stands for something missing, and the icon.
  static Color wellFill(BuildContext context) =>
      context.surfaceColor(SurfaceRole.inset);
  static Color wellInk(BuildContext context) => context.palette.secondary;

  /// Behind a message that is marked.
  static Color bubbleFill(BuildContext context) => context.palette.ask;
}
