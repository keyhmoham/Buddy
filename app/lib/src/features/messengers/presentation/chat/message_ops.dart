import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../domain/models/messenger.dart';

/// Reads a place the person typed: "35.7, 51.4", "geo:35.7,51.4" or a map link that carries the point ("@35.7,51.4", "?q=35.7,51.4",
/// "ll=…", "mlat=…&mlon=…"). Null when there is none, or it is not on Earth.
({double lat, double lng})? parsePlace(String text) {
  final t = text.trim();
  final m = RegExp(r'(-?\d{1,3}(?:\.\d+)?)\s*[,;\s]\s*(-?\d{1,3}(?:\.\d+)?)').firstMatch(t.replaceAll('%2C', ','));
  var lat = m == null ? null : double.tryParse(m.group(1)!);
  var lng = m == null ? null : double.tryParse(m.group(2)!);
  if (lat == null || lng == null) {
    final a = RegExp(r'mlat=(-?[\d.]+)').firstMatch(t);
    final b = RegExp(r'mlon=(-?[\d.]+)').firstMatch(t);
    lat = a == null ? null : double.tryParse(a.group(1)!);
    lng = b == null ? null : double.tryParse(b.group(1)!);
  }
  if (lat == null || lng == null || lat.abs() > 90 || lng.abs() > 180) return null;
  return (lat: lat, lng: lng);
}

/// "geo:lat,lng" (what the node gives a location message) as a link to a map.
Uri? mapLink(String geo) {
  final p = parsePlace(geo.replaceFirst('geo:', ''));
  if (p == null) return null;
  return Uri.https('www.openstreetmap.org', '/', {'mlat': '${p.lat}', 'mlon': '${p.lng}', 'zoom': '16'});
}

/// A time for a scheduled message: a date, then an hour. Null when cancelled.
Future<DateTime?> askScheduleTime(BuildContext context) async {
  final now = DateTime.now();
  final day = await showDatePicker(
    context: context,
    initialDate: now,
    firstDate: now,
    lastDate: now.add(const Duration(days: 365)),
  );
  if (day == null || !context.mounted) return null;
  final t = await showTimePicker(
    context: context,
    initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 30))),
  );
  if (t == null) return null;
  final at = DateTime(day.year, day.month, day.day, t.hour, t.minute);
  return at.isAfter(now.add(const Duration(seconds: 10))) ? at : null;
}

/// The chat's disappearing-message timer: off, or one of the network's choices (milliseconds, as the chat's caps list them).
Future<int?> pickDisappear(BuildContext context, BridgedCaps caps, int current) {
  String label(int s) {
    final l = context.l10n;
    if (s == 0) return l.disappearOff;
    if (s <= 86400) return l.disappearDay;
    if (s <= 7 * 86400) return l.disappearWeek;
    if (s <= 31 * 86400) return l.disappearMonth;
    return l.disappearQuarter;
  }

  final options = [0, for (final ms in caps.disappearingMs) ms ~/ 1000];
  return showSettingsChoice<int>(
    context,
    title: context.l10n.disappearingMessages,
    value: current,
    choices: [for (final s in options) AppChoice(s, label(s))],
  );
}
