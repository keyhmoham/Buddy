import 'dart:math' as math;
import '../../../core/l10n/l10n.dart';

DateTime? parseT(Object? v) {
  if (v is String) return DateTime.tryParse(v);
  if (v is DateTime) return v;
  return null;
}

/// Renders a duration in seconds as a compact human string.
String fmtDur(int seconds) =>
    appDigits(_fmtDurText(seconds));

String _fmtDurText(int seconds) {
  if (seconds <= 0) return '0s';
  if (seconds < 60) return '${seconds}s';
  if (seconds < 3600) {
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return s == 0 ? '${m}m' : appL10n.mS(m, s);
  }
  final h = seconds ~/ 3600;
  final m = (seconds % 3600) ~/ 60;
  return m == 0 ? '${h}h' : appL10n.hM2(h, m);
}

/// Renders a time relative to [now] (e.g. "in 5m", "2m ago").
String fmtRel(DateTime t, DateTime now) =>
    appDigits(_fmtRelText(t, now));

String _fmtRelText(DateTime t, DateTime now) {
  final d = t.difference(now);
  if (d.isNegative) {
    final ago = d.abs();
    if (ago.inSeconds < 5) return appL10n.justNow;
    if (ago.inSeconds < 60) return appL10n.sAgo(ago.inSeconds);
    if (ago.inMinutes < 60) return appL10n.mAgo(ago.inMinutes);
    if (ago.inHours < 24) return appL10n.hAgo(ago.inHours);
    final local = t.toLocal();
    return '${local.month}/${local.day} ${two(local.hour)}:${two(local.minute)}';
  }
  if (d.inSeconds < 60) return appL10n.inS(math.max(0, d.inSeconds));
  if (d.inMinutes < 60) return appL10n.inM(d.inMinutes);
  if (d.inHours < 24) return appL10n.inH(d.inHours);
  final local = t.toLocal();
  return '${local.month}/${local.day} ${two(local.hour)}:${two(local.minute)}';
}

String two(int n) => n.toString().padLeft(2, '0');
