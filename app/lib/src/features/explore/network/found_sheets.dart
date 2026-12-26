import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../../../core/network/cached_image.dart';
import '../../../core/network/messenger_api.dart';
import '../../../data/models/messenger.dart';
import '../../../data/models/messenger_find.dart';
import '../../bridges/chat/room_adapter.dart';
import '../../bridges/network_mark.dart';
import '../../bridges/profile/profile_page.dart' show ProfileAvatar;
import '../explore_text.dart';
import 'network_search.dart';

String _lang(BuildContext context) => Localizations.localeOf(context).languageCode;

/// 12.4K, or ۱۲٫۴ هزار.
String shortCount(BuildContext context, int n) => intl.NumberFormat.compact(locale: _lang(context)).format(n);

String countOf(BuildContext context, int n) => intl.NumberFormat.decimalPattern(_lang(context)).format(n);

/// The time today, the day this year, else the date.
String foundWhen(BuildContext context, int ts) {
  if (ts <= 0) return '';
  final at = DateTime.fromMillisecondsSinceEpoch(ts), now = DateTime.now();
  final l = _lang(context);
  if (at.year == now.year && at.month == now.month && at.day == now.day) return intl.DateFormat.Hm(l).format(at);
  return (at.year == now.year ? intl.DateFormat.MMMd(l) : intl.DateFormat.yMMMd(l)).format(at);
}

/// A name or text as it reads by itself, whatever the page's direction (a Persian page shows "#flutter", not "flutter#").
String isolated(String s) => s.isEmpty ? s : '\u2068$s\u2069';

TextDirection textDirectionOf(String s) => intl.Bidi.detectRtlDirectionality(s) ? TextDirection.rtl : TextDirection.ltr;

String membersLine(BuildContext context, String kind, int n, {String platform = 'telegram'}) {
  final c = shortCount(context, n);
  return switch (kind) {
    FindKinds.channels when platform == 'telegram' || platform == 'whatsapp' => exploreText(context, '$c subscribers', '$c دنبال‌کننده'),
    FindKinds.apps || FindKinds.bots => exploreText(context, '$c users', '$c کاربر'),
    FindKinds.feeds => exploreText(context, '$c likes', '$c پسند'),
    _ => exploreText(context, '$c members', '$c عضو'),
  };
}

/// The picture of something found, with its network's badge.
class FoundAvatar extends StatelessWidget {
  const FoundAvatar({super.key, required this.found, required this.api, this.radius = 20});
  final FoundAt found;
  final MessengerApi api;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final h = found.hit;
    return SizedBox.square(
      dimension: radius * 2 + 3,
      child: Stack(children: [
        ProfileAvatar(name: h.title, id: h.id, url: h.avatar.isEmpty ? null : api.mediaUrlNow(h.avatar), radius: radius),
        PositionedDirectional(end: 0, bottom: 0, child: NetworkMark(network: found.source.platform, size: radius * .75)),
      ]),
    );
  }
}

/// A still picture of something found.
class FoundPicture extends StatelessWidget {
  const FoundPicture({super.key, required this.url, this.cacheWidth = 360});
  final String url;
  final int cacheWidth;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Image(
      image: cachedNetworkImage(url, cacheWidth: cacheWidth),
      fit: BoxFit.cover,
      frameBuilder: (_, child, frame, now) => frame != null || now ? child : ColoredBox(color: scheme.surfaceContainerHighest),
      errorBuilder: (_, __, ___) => ColoredBox(color: scheme.surfaceContainerHighest, child: Icon(Icons.broken_image_outlined, color: scheme.onSurfaceVariant)),
    );
  }
}

/// The mark over a video's still.
class PlayMark extends StatelessWidget {
  const PlayMark({super.key, this.size = 26});
  final double size;

  @override
  Widget build(BuildContext context) => Container(width: size, height: size, decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle), child: Icon(Icons.play_arrow_rounded, size: size * .68, color: Colors.white));
}

/// Keeps what the network marked sensitive covered until the person asks for it.
class SensitiveCover extends StatefulWidget {
  const SensitiveCover({super.key, required this.covered, required this.child, this.compact = false});
  final bool covered, compact;
  final Widget child;

  @override
  State<SensitiveCover> createState() => _SensitiveCoverState();
}

class _SensitiveCoverState extends State<SensitiveCover> {
  bool _shown = false;

  @override
  Widget build(BuildContext context) {
    if (!widget.covered || _shown) return widget.child;
    final scheme = Theme.of(context).colorScheme;
    // The picture is not even loaded while it is covered.
    if (widget.compact) return ColoredBox(color: scheme.surfaceContainerHighest, child: Center(child: Icon(Icons.visibility_off_outlined, color: scheme.onSurfaceVariant)));
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
      decoration: BoxDecoration(color: scheme.surfaceContainerHighest, borderRadius: BorderRadius.circular(16)),
      child: Column(children: [
        Icon(Icons.visibility_off_outlined, color: scheme.onSurfaceVariant),
        const SizedBox(height: 8),
        Text(exploreText(context, 'Marked as sensitive by the network', 'این شبکه آن را حساس علامت زده است'), textAlign: TextAlign.center),
        TextButton(onPressed: () => setState(() => _shown = true), child: Text(exploreText(context, 'Show it', 'نمایش'))),
      ]),
    );
  }
}

/// Likes, reposts, replies and views, only those the network told.
class FoundCounts extends StatelessWidget {
  const FoundCounts({super.key, required this.hit, this.size = 11.5});
  final Found hit;
  final double size;

  static bool any(Found h) => h.views + h.likes + h.reposts + h.replies > 0;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    Widget one(IconData i, int n) => Row(mainAxisSize: MainAxisSize.min, children: [Icon(i, size: size + 2, color: color), const SizedBox(width: 3), Text(shortCount(context, n), style: TextStyle(fontSize: size, color: color))]);
    return Wrap(spacing: 12, children: [
      if (hit.likes > 0) one(Icons.favorite_border_rounded, hit.likes),
      if (hit.reposts > 0) one(Icons.repeat_rounded, hit.reposts),
      if (hit.replies > 0) one(Icons.chat_bubble_outline_rounded, hit.replies),
      if (hit.views > 0) one(Icons.visibility_outlined, hit.views),
    ]);
  }
}

/// A post or message on its own: who and where, the whole text, its media, and the way to its chat.
class FoundPostSheet extends StatelessWidget {
  const FoundPostSheet({super.key, required this.found, required this.api, required this.onLink, this.onLeave, this.onOpenChat, this.note = ''});
  final FoundAt found;

  /// Why the message is shown here and not where it stands.
  final String note;
  final MessengerApi api;
  final void Function(BuildContext context)? onOpenChat;
  final void Function(BuildContext context, String url) onLink;

  /// Opens the message on the network's own site.
  final void Function(BuildContext context, String url)? onLeave;

  @override
  Widget build(BuildContext context) {
    final h = found.hit;
    final m = h.message!;
    final scheme = Theme.of(context).colorScheme;
    final net = networkName(found.source.platform);
    final by = m.sender.me ? exploreText(context, 'You', 'شما') : m.sender.name;
    final body = bridgedBody(context, m, scheme.onSurface, api: api, onOpenLink: (u) => onLink(context, '$u'));
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          FoundAvatar(found: found, api: api, radius: 22),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(h.where.isEmpty ? h.title : h.where, textDirection: textDirectionOf(h.where.isEmpty ? h.title : h.where), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              Text([if (by.isNotEmpty && by != h.where && by != h.title) by, net, foundWhen(context, m.ts)].where((s) => s.isNotEmpty).join(' · '), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant)),
            ]),
          ),
        ]),
        if (note.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 10), child: Text(note, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant))),
        const SizedBox(height: 14),
        SensitiveCover(covered: h.sensitive, child: Align(alignment: AlignmentDirectional.centerStart, child: body)),
        if (FoundCounts.any(h)) Padding(padding: const EdgeInsets.only(top: 14), child: FoundCounts(hit: h, size: 13)),
        const SizedBox(height: 18),
        Row(children: [
          if (onOpenChat != null)
            Expanded(
              child: FilledButton(
                key: const ValueKey('found-open-chat'),
                onPressed: () {
                  final root = Navigator.of(context, rootNavigator: true).context;
                  Navigator.of(context).pop();
                  onOpenChat!(root);
                },
                child: Text(switch (h.open) {
                  'start' => exploreText(context, 'Message', 'پیام دادن'),
                  'peek' => exploreText(context, 'See the channel', 'دیدن کانال'),
                  _ => exploreText(context, 'Open the chat', 'باز کردن گفتگو'),
                }),
              ),
            ),
          if (onOpenChat != null && h.url.isNotEmpty) const SizedBox(width: 10),
          if (h.url.isNotEmpty) Expanded(child: OutlinedButton(onPressed: () => (onLeave ?? onLink)(context, h.url), child: Text(exploreText(context, 'Open on $net', 'باز کردن در $net'), maxLines: 1, overflow: TextOverflow.ellipsis))),
        ]),
      ]),
    );
  }
}

/// A public chat whose messages cannot be read before joining: what it says about itself, and Join.
class FoundInfoSheet extends StatefulWidget {
  const FoundInfoSheet({super.key, required this.found, required this.peek, required this.api, this.onJoin});
  final FoundAt found;
  final FoundPeek peek;
  final MessengerApi api;
  final Future<String> Function()? onJoin;

  @override
  State<FoundInfoSheet> createState() => _FoundInfoSheetState();
}

class _FoundInfoSheetState extends State<FoundInfoSheet> {
  bool _busy = false;
  String _said = '';

  Future<void> _join() async {
    setState(() {
      _busy = true;
      _said = '';
    });
    try {
      final id = await widget.onJoin!();
      if (!mounted) return;
      if (id.isNotEmpty) {
        Navigator.of(context).pop(id);
      } else {
        setState(() => _said = exploreText(context, 'Joined. It opens in the network’s own app.', 'عضو شدید. در برنامه‌ی خود شبکه باز می‌شود.'));
      }
    } on GatewayException catch (e) {
      if (mounted) setState(() => _said = e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.found.hit;
    final scheme = Theme.of(context).colorScheme;
    final about = widget.peek.profile?.about.isNotEmpty ?? false ? widget.peek.profile!.about : h.text;
    final members = widget.peek.chat.members > 0 ? widget.peek.chat.members : h.members;
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        FoundAvatar(found: widget.found, api: widget.api, radius: 38),
        const SizedBox(height: 12),
        Text(h.title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
        Text([if (h.handle.isNotEmpty) isolated(h.handle), if (members > 0) membersLine(context, h.kind, members, platform: widget.found.source.platform)].join(' · '), textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant)),
        if (about.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 14), child: Text(about, textAlign: TextAlign.center)),
        Padding(padding: const EdgeInsets.only(top: 14), child: Text(_said.isEmpty ? exploreText(context, 'Its messages show after you join.', 'پیام‌های آن پس از عضویت دیده می‌شود.') : _said, textAlign: TextAlign.center, style: TextStyle(fontSize: 12.5, color: scheme.onSurfaceVariant))),
        if (widget.onJoin != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton(
                onPressed: _busy ? null : _join,
                child: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(exploreText(context, 'Join', 'عضویت')),
              ),
            ),
          ),
      ]),
    );
  }
}
