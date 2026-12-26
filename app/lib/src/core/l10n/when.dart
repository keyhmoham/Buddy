import 'package:flutter/widgets.dart';
import 'package:intl/intl.dart' as intl;

String _lang(BuildContext context) =>
    Localizations.localeOf(context).languageCode;

/// The locale for dates. American English is built into intl; the others are
/// there once the app has loaded its texts.
String _dates(BuildContext context) {
  final l = _lang(context);
  return l == 'en' ? 'en_US' : l;
}

/// The time of day, in the page's digits.
String clockOf(BuildContext context, DateTime at) =>
    intl.DateFormat.Hm(_dates(context)).format(at.toLocal());

/// When something happened, as short as it can be said: the time today, then
/// "Yesterday", the day of this week, the day of this year, or the date.
String whenOf(BuildContext context, DateTime? at, {DateTime? now}) {
  if (at == null || at.millisecondsSinceEpoch <= 0) return '';
  at = at.toLocal();
  now = (now ?? DateTime.now()).toLocal();
  final l = _dates(context);
  final days = DateTime.utc(
    now.year,
    now.month,
    now.day,
  ).difference(DateTime.utc(at.year, at.month, at.day)).inDays;
  if (days == 0) return clockOf(context, at);
  if (days == 1) return l == 'fa' ? 'دیروز' : 'Yesterday';
  if (days > 1 && days < 7) {
    return (l == 'fa' ? intl.DateFormat.EEEE(l) : intl.DateFormat.E(l)).format(
      at,
    );
  }
  return (at.year == now.year
          ? intl.DateFormat.MMMd(l)
          : intl.DateFormat.yMMMd(l))
      .format(at);
}

/// How long ago: "5 min", "2 h", then [whenOf].
String agoOf(BuildContext context, DateTime? at, {DateTime? now}) {
  if (at == null) return '';
  final past = (now ?? DateTime.now()).difference(at);
  final fa = _lang(context) == 'fa';
  String n(int v) => intl.NumberFormat.decimalPattern(fa ? 'fa' : 'en').format(v);
  if (past.inMinutes < 1) return fa ? 'اکنون' : 'now';
  if (past.inHours < 1) return '${n(past.inMinutes)} ${fa ? 'دقیقه' : 'min'}';
  if (past.inDays < 1) return '${n(past.inHours)} ${fa ? 'ساعت' : 'h'}';
  return whenOf(context, at, now: now);
}
