import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' as intl;

/// English and Persian copy written where it is used, for text that has one
/// place in the app. What is said in more than one place is in the .arb files.
String inlineText(BuildContext context, String en, String fa) =>
    Localizations.localeOf(context).languageCode == 'fa' ? fa : en;

/// 12.4K, or ۱۲٫۴ هزار: "3.6K", "48K", "1.2M": a tenth only while the number is under ten.
String shortCount(BuildContext context, int n) {
  for (final unit in const [1000000000, 1000000, 1000]) {
    if (n >= unit * 10) {
      n = (n / unit).round() * unit;
      break;
    }
    if (n >= unit) break;
  }
  return intl.NumberFormat.compact(locale: Localizations.localeOf(context).languageCode).format(n);
}

/// A name or text as it reads by itself, whatever the page's direction (a Persian page shows "#flutter", not "flutter#").
String isolated(String s) => s.isEmpty ? s : '\u2068$s\u2069';

/// "@name", with the sign before the name on a Persian page too (it would show "name@").
String atName(Object? handle) => '\u200E@${'$handle'.replaceFirst(RegExp(r'^@+'), '')}';
