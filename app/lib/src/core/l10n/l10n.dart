import 'package:flutter/widgets.dart';

import '../../../l10n/app_localizations.dart';
import '../../../l10n/app_localizations_en.dart';
import 'app_locales.dart';
import 'static_labels.dart';

export '../../../l10n/app_localizations.dart';
export 'app_locales.dart';
export 'static_labels.dart';

/// The strings for the language the app is showing, for code with no
/// [BuildContext]. Widgets use `context.l10n`, which also rebuilds them when the
/// language changes; this does not.
AppLocalizations get appL10n => lookupAppLocalizations(AppLocales.current);

final AppLocalizations _englishFallback = AppLocalizationsEn();

extension TootiL10n on BuildContext {
  /// The translated strings for the current locale. Outside a localized app
  /// (an isolated widget test, a preview) English is used rather than failing.
  AppLocalizations get l10n => Localizations.of<AppLocalizations>(this, AppLocalizations) ?? _englishFallback;
}

/// Looser lookup for display text that mixes data with a translatable phrase,
/// such as "125 credits" or "1 waiting · bank": tries the whole string, then
/// each " · " part, then a leading number followed by a known phrase. Anything
/// unknown (names, ids, server text) comes back unchanged.
extension LooseLabels on AppLocalizations {
  static final _lead = RegExp(r'^([^\d\s]{0,3}\d[\d.,]*\s?[KMBkmb]?)\s+(.+)$');

  String dataLoose(String s) {
    final exact = data(s);
    if (exact != s) return exact;
    // "OWNER" and "owner" fall back to the "Owner" entry.
    if (s.length > 1 && s != s.trim()) return s;
    if (s.length > 1) {
      final title = s[0].toUpperCase() + s.substring(1).toLowerCase();
      if (title != s) {
        final t = data(title);
        if (t != title) return t;
      }
    }
    if (s.contains(' · ')) return s.split(' · ').map(dataLoose).join(' · ');
    final m = _lead.firstMatch(s);
    if (m != null) {
      final rest = data(m.group(2)!);
      if (rest != m.group(2)) return '${m.group(1)} $rest';
    }
    return s;
  }
}

/// A text that carries something of its own, in both languages. The fixed ones
/// go through [StaticLabels.data] or the .arb files.
String inLanguage(String en, String fa) => appL10n.localeName.startsWith('fa') ? fa : en;

/// [text] with the digits of the app's language.
String appDigits(String text) => appL10n.localeName.startsWith('fa')
    ? text.replaceAllMapped(RegExp('[0-9]'), (m) => String.fromCharCode(0x06F0 + int.parse(m[0]!)))
    : text;

/// The reading direction of a piece of text, from its first strong character
/// (the rule the Unicode bidi algorithm uses for a paragraph): Persian, Arabic
/// and Hebrew letters give right-to-left, Latin and other letters give
/// left-to-right. Digits, punctuation and emoji are neutral and skipped.
/// Null when there is no letter at all.
TextDirection? scriptDirectionOf(String text) {
  for (final r in text.runes) {
    if ((r >= 0x0590 && r <= 0x08FF) || (r >= 0xFB1D && r <= 0xFDFF) || (r >= 0xFE70 && r <= 0xFEFF)) {
      return TextDirection.rtl;
    }
    // Latin, Greek, Cyrillic and the other left-to-right letters.
    if ((r >= 0x41 && r <= 0x5A) ||
        (r >= 0x61 && r <= 0x7A) ||
        (r >= 0xC0 && r <= 0x24F) ||
        (r >= 0x370 && r <= 0x58F) ||
        (r >= 0x1E00 && r <= 0x1FFF)) {
      return TextDirection.ltr;
    }
  }
  return null;
}

/// Lays [child] out in the direction of [text] rather than the app's: an
/// English message in the Persian app reads (and ends its punctuation) the
/// English way, and a Persian one in the English app the Persian way. The
/// surrounding layout still follows the app's direction.
class AutoDirection extends StatelessWidget {
  const AutoDirection({super.key, required this.text, required this.child});

  final String text;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final want = scriptDirectionOf(text);
    if (want == null || want == Directionality.of(context)) return child;
    return Directionality(textDirection: want, child: child);
  }
}
