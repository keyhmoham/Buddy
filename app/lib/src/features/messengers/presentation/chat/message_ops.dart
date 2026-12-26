import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../domain/models/messenger.dart';
import '../network_mark.dart';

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

Future<({double lat, double lng, String name})?> askLocation(BuildContext context) {
  final c = TextEditingController();
  final n = TextEditingController();
  return showDialog<({double lat, double lng, String name})>(
    context: context,
    builder: (context) => StatefulBuilder(builder: (context, set) {
      var bad = false;
      return StatefulBuilder(builder: (context, set2) {
        return AlertDialog(
          title: Text(context.l10n.sendLocation),
          content: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(key: const ValueKey('place-point'), controller: c, autofocus: true, decoration: InputDecoration(labelText: context.l10n.locationHint)),
            SizedBox(height: context.space(8)),
            TextField(key: const ValueKey('place-name'), controller: n, decoration: InputDecoration(labelText: context.l10n.placeName)),
            if (bad) Padding(padding: context.insets(const EdgeInsets.only(top: 8)), child: Text(context.l10n.locationInvalid, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ]),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
            FilledButton(
              key: const ValueKey('place-send'),
              onPressed: () {
                final p = parsePlace(c.text);
                if (p == null) {
                  bad = true;
                  set2(() {});
                  return;
                }
                Navigator.pop(context, (lat: p.lat, lng: p.lng, name: n.text.trim()));
              },
              child: Text(context.l10n.send),
            ),
          ],
        );
      });
    }),
  );
}

Future<({String name, String phone})?> askContact(BuildContext context) {
  final n = TextEditingController();
  final p = TextEditingController();
  return showDialog<({String name, String phone})>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(context.l10n.sendContact),
      content: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(key: const ValueKey('contact-name'), controller: n, autofocus: true, decoration: InputDecoration(labelText: context.l10n.contactName)),
        SizedBox(height: context.space(8)),
        TextField(key: const ValueKey('contact-phone'), controller: p, keyboardType: TextInputType.phone, decoration: InputDecoration(labelText: context.l10n.contactPhone)),
      ]),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.cancel)),
        FilledButton(
          key: const ValueKey('contact-send'),
          onPressed: () {
            if (n.text.trim().isEmpty || p.text.replaceAll(RegExp(r'\D'), '').length < 5) return;
            Navigator.pop(context, (name: n.text.trim(), phone: p.text.trim()));
          },
          child: Text(context.l10n.send),
        ),
      ],
    ),
  );
}

/// A time for a scheduled message: a date, then an hour. Null when cancelled.
Future<DateTime?> askScheduleTime(BuildContext context) async {
  final now = DateTime.now();
  final day = await showDatePicker(context: context, initialDate: now, firstDate: now, lastDate: now.add(const Duration(days: 365)));
  if (day == null || !context.mounted) return null;
  final t = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(now.add(const Duration(minutes: 30))));
  if (t == null) return null;
  final at = DateTime(day.year, day.month, day.day, t.hour, t.minute);
  return at.isAfter(now.add(const Duration(seconds: 10))) ? at : null;
}

/// The chats a message can be forwarded to: those of the same account, newest first.
Future<BridgedChat?> pickForwardTarget(BuildContext context, MessengerRepository repo, BridgedChat from) {
  final targets = [
    for (final c in repo.chats)
      if (c.id != from.id && c.platform == from.platform && c.loginId == from.loginId && !c.blocked) c
  ]..sort((a, b) => b.activityAt.compareTo(a.activityAt));
  var q = '';
  return showAppSheet<BridgedChat>(
    context,
    StatefulBuilder(builder: (context, set) {
        final shown = [for (final c in targets) if (q.isEmpty || c.title.toLowerCase().contains(q.toLowerCase())) c];
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .7,
            child: Column(children: [
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 8)),
                child: TextField(key: const ValueKey('forward-search'), decoration: const InputDecoration(prefixIcon: Icon(AppIcons.search), isDense: true), onChanged: (v) => set(() => q = v)),
              ),
              Expanded(
                child: ListView(children: [
                  for (final c in shown)
                    ListTile(key: ValueKey('forward-to-${c.id}'), leading: NetworkMark(network: c.platform, size: 28), title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis), onTap: () => Navigator.pop(context, c)),
                ]),
              ),
            ]),
          ),
        );
    }),
    fullScreen: false,
  );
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
  return showAppSheet<int>(
    context,
    Builder(builder: (context) => SafeArea(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Padding(padding: context.insets(const EdgeInsets.only(bottom: 8)), child: Text(context.l10n.disappearingMessages, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700)))),
        for (final s in options)
          ListTile(key: ValueKey('ttl-$s'), title: Text(label(s)), trailing: s == current ? const Icon(AppIcons.check) : null, onTap: () => Navigator.pop(context, s)),
      ]),
    )),
    fullScreen: false,
  );
}
