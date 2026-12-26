import 'package:flutter/material.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';

/// The measures every page shares, as they are in the app's own design; in a
/// widget ask for `context.metrics`.
abstract final class AppMetrics {
  static const gutter = 16.0;

  /// The bar at the top of a tab: 12 above it, 8 below.
  static const barTop = 12.0, bar = 48.0, barBottom = 8.0;
  static const field = 48.0;
  static const tap = 44.0;
  static const avatar = 44.0;
  static const rowGap = 12.0;
  static const row = 64.0;
}

/// [AppMetrics] in the theme that is on.
@immutable
class ThemeMetrics {
  const ThemeMetrics(this._context);
  final BuildContext _context;

  double get gutter => _context.space(_context.style(SpaceProps.page));
  double get barTop => _context.space(AppMetrics.barTop);
  double get bar => _context.style(SizeProps.bar);
  double get barBottom => _context.space(AppMetrics.barBottom);
  double get field => _context.style(SizeProps.field);
  double get tap => _context.style(SizeProps.target);
  double get avatar => _context.style(SizeProps.avatar);
  double get rowGap => _context.space(_context.style(SpaceProps.rowGap));
  double get row => _context.style(SizeProps.row);
}

extension ThemeMetricsContext on BuildContext {
  ThemeMetrics get metrics => ThemeMetrics(this);
}

/// [n] in the digits of the page's language; more than 99 is "99+".
String countLabel(BuildContext context, int n) =>
    localDigits(context, n > 99 ? '99+' : '$n');

/// [text] with the digits of the page's language.
String localDigits(BuildContext context, String text) =>
    Localizations.localeOf(context).languageCode == 'fa'
    ? persianDigits(text)
    : text;

String persianDigits(String text) => text.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x06F0 + int.parse(m[0]!)),
);
