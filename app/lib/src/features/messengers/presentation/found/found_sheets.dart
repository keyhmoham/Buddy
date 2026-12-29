import 'package:flutter/material.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/when.dart';
import '../../../../core/network/cached_image.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_text_field.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../domain/models/messenger_group.dart';
import '../chat/room_adapter.dart';
import '../network_mark.dart';
import '../row_avatar.dart';

String _lang(BuildContext context) => Localizations.localeOf(context).languageCode;

String countOf(BuildContext context, int n) => intl.NumberFormat.decimalPattern(_lang(context)).format(n);

String foundWhen(BuildContext context, int ts) => whenOf(context, DateTime.fromMillisecondsSinceEpoch(ts));

String membersLine(BuildContext context, String kind, int n, {String platform = 'telegram'}) {
  final c = shortCount(context, n);
  return switch (kind) {
    FindKinds.channels when platform == 'telegram' || platform == 'whatsapp' => inlineText(
      context,
      '$c subscribers',
      '$c دنبال‌کننده',
    ),
    FindKinds.people => inlineText(context, '$c followers', '$c دنبال‌کننده'),
    FindKinds.apps || FindKinds.bots => inlineText(context, '$c users', '$c کاربر'),
    FindKinds.feeds => inlineText(context, '$c likes', '$c پسند'),
    _ => inlineText(context, '$c members', '$c عضو'),
  };
}

/// The picture of something found, with its network's badge.
class FoundAvatar extends StatelessWidget {
  const FoundAvatar({super.key, required this.found, required this.api, this.size = 44});
  final FoundAt found;
  final MessengerApi api;
  final double size;

  @override
  Widget build(BuildContext context) {
    final h = found.hit;
    // A message shows where it is, not who wrote it.
    return RowAvatar(
      name: h.message != null && h.where.isNotEmpty ? h.where : h.title,
      url: h.avatar.isEmpty ? null : api.mediaUrl(h.avatar),
      network: found.source.platform,
      size: size,
    );
  }
}

/// A still picture of something found.
class FoundPicture extends StatelessWidget {
  const FoundPicture({super.key, required this.url, this.cacheWidth = 360, this.fit = BoxFit.cover, this.onShown});
  final String url;
  final int cacheWidth;
  final BoxFit fit;

  /// Told, more than once, when there is something to see: the picture, or that it did not come.
  final VoidCallback? onShown;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Image(
      image: cachedNetworkImage(url, cacheWidth: cacheWidth),
      fit: fit,
      frameBuilder: (_, child, frame, now) {
        if (frame == null && !now) return ColoredBox(color: scheme.surfaceContainerHighest);
        _tell();
        return child;
      },
      errorBuilder: (_, _, _) {
        _tell();
        return ColoredBox(
          color: scheme.surfaceContainerHighest,
          child: Icon(AppIcons.imageOff, color: scheme.onSurfaceVariant),
        );
      },
    );
  }

  /// Not while building: who hears it may rebuild.
  void _tell() {
    if (onShown case final told?) WidgetsBinding.instance.addPostFrameCallback((_) => told());
  }
}

/// The mark over a video's still.
class PlayMark extends StatelessWidget {
  const PlayMark({super.key, this.size = 26});
  final double size;

  @override
  Widget build(BuildContext context) => Container(
    width: size,
    height: size,
    decoration: const BoxDecoration(color: Colors.black54, shape: BoxShape.circle),
    child: Icon(AppIcons.play, size: size * .68, color: Colors.white),
  );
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
    if (widget.compact) {
      return ColoredBox(
        color: scheme.surfaceContainerHighest,
        child: Center(child: Icon(AppIcons.eyeOff, color: scheme.onSurfaceVariant)),
      );
    }
    return Container(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 28, horizontal: 16)),
      decoration: ShapeDecoration(
        color: scheme.surfaceContainerHighest,
        shape: context.style.shapeOf(context.corners(16)),
      ),
      child: Column(
        children: [
          Icon(AppIcons.eyeOff, color: scheme.onSurfaceVariant),
          SizedBox(height: context.space(8)),
          Text(
            inlineText(context, 'Marked as sensitive by the network', 'این شبکه آن را حساس علامت زده است'),
            textAlign: TextAlign.center,
          ),
          TextButton(
            onPressed: () => setState(() => _shown = true),
            child: Text(inlineText(context, 'Show it', 'نمایش')),
          ),
        ],
      ),
    );
  }
}

/// Likes, reposts, replies and views, only those the network told.
class FoundCounts extends StatelessWidget {
  const FoundCounts({super.key, required this.hit, this.size});
  final Found hit;
  final double? size;

  static bool any(Found h) => h.views + h.likes + h.reposts + h.replies > 0;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).colorScheme.onSurfaceVariant;
    final size = this.size ?? context.text.small;
    Widget one(IconData i, int n) => Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Icon(i, size: size + 2, color: color),
        SizedBox(width: context.space(3)),
        Text(
          shortCount(context, n),
          style: TextStyle(fontSize: size, color: color),
        ),
      ],
    );
    return Wrap(
      spacing: context.space(12),
      children: [
        if (hit.likes > 0) one(AppIcons.heart, hit.likes),
        if (hit.reposts > 0) one(AppIcons.repeat, hit.reposts),
        if (hit.replies > 0) one(AppIcons.chat, hit.replies),
        if (hit.views > 0) one(AppIcons.eye, hit.views),
      ],
    );
  }
}

/// A post or message on its own: who and where, the whole text, its media, and the way to its chat.
class FoundPostSheet extends StatelessWidget {
  const FoundPostSheet({
    super.key,
    required this.found,
    required this.api,
    required this.onLink,
    this.onLeave,
    this.onOpenChat,
    this.note = '',
  });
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
    final by = m.sender.me ? inlineText(context, 'You', 'شما') : m.sender.name;
    final body = bridgedBody(context, m, scheme.onSurface, api: api, onOpenLink: (u) => onLink(context, '$u'));
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(20, 4, 20, 20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              FoundAvatar(found: found, api: api, size: 44),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      h.where.isEmpty ? h.title : h.where,
                      textDirection: textDirectionOf(h.where.isEmpty ? h.title : h.where),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.body),
                    ),
                    Text(
                      [
                        if (by.isNotEmpty && by != h.where && by != h.title) by,
                        net,
                        foundWhen(context, m.ts),
                      ].where((s) => s.isNotEmpty).join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (note.isNotEmpty)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 10)),
              child: Text(
                note,
                style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
              ),
            ),
          SizedBox(height: context.space(14)),
          SensitiveCover(
            covered: h.sensitive,
            child: Align(alignment: AlignmentDirectional.centerStart, child: body),
          ),
          if (FoundCounts.any(h))
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 14)),
              child: FoundCounts(hit: h, size: 13),
            ),
          SizedBox(height: context.space(18)),
          Row(
            children: [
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
                      'start' => inlineText(context, 'Message', 'پیام دادن'),
                      'peek' => inlineText(context, 'See the channel', 'دیدن کانال'),
                      _ => inlineText(context, 'Open the chat', 'باز کردن گفتگو'),
                    }),
                  ),
                ),
              if (onOpenChat != null && h.url.isNotEmpty) SizedBox(width: context.space(10)),
              if (h.url.isNotEmpty)
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => (onLeave ?? onLink)(context, h.url),
                    child: Text(
                      inlineText(context, 'Open on $net', 'باز کردن در $net'),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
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
        setState(
          () => _said = inlineText(
            context,
            'Joined. It opens in the network’s own app.',
            'عضو شدید. در برنامه‌ی خود شبکه باز می‌شود.',
          ),
        );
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
      padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          FoundAvatar(found: widget.found, api: widget.api, size: 76),
          SizedBox(height: context.space(12)),
          Text(
            h.title,
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: context.weight(700)),
          ),
          Text(
            [
              if (h.handle.isNotEmpty) isolated(h.handle),
              if (members > 0) membersLine(context, h.kind, members, platform: widget.found.source.platform),
            ].join(' · '),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          if (about.isNotEmpty)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 14)),
              child: Text(about, textAlign: TextAlign.center),
            ),
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 14)),
            child: Text(
              _said.isEmpty
                  ? inlineText(context, 'Its messages show after you join.', 'پیام‌های آن پس از عضویت دیده می‌شود.')
                  : _said,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
          ),
          if (widget.onJoin != null)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 16)),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton(
                  onPressed: _busy ? null : _join,
                  child: _busy
                      ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                      : Text(inlineText(context, 'Join', 'عضویت')),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Where an answer to a post, or a quote of it, is written. What is typed stays when sending fails.
class FoundReplySheet extends StatefulWidget {
  const FoundReplySheet({super.key, required this.found, required this.api, required this.onSend, this.quote = false});
  final FoundAt found;
  final MessengerApi api;
  final bool quote;
  final Future<Found> Function(String text) onSend;

  /// Bluesky's limit, in characters as a reader counts them.
  static const most = 300;

  @override
  State<FoundReplySheet> createState() => _FoundReplySheetState();
}

class _FoundReplySheetState extends State<FoundReplySheet> {
  final _text = TextEditingController();
  bool _busy = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _text.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = '';
    });
    try {
      final f = await widget.onSend(_text.text.trim());
      if (mounted) Navigator.of(context).pop(f);
    } on GatewayException catch (e) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = e.message;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final h = widget.found.hit;
    final scheme = Theme.of(context).colorScheme;
    final text = _text.text.trim();
    final left = FoundReplySheet.most - text.characters.length;
    final body = h.message?.body.trim() ?? '';
    final net = networkName(widget.found.source.platform);
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(20, 4, 20, 20)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            widget.quote
                ? inlineText(context, 'Quote ${isolated(h.title)}', 'نقل از ${isolated(h.title)}')
                : inlineText(context, 'Reply to ${isolated(h.title)}', 'پاسخ به ${isolated(h.title)}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700)),
          ),
          if (body.isNotEmpty)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 6)),
              child: Text(
                body,
                textDirection: textDirectionOf(body),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
              ),
            ),
          SizedBox(height: context.space(12)),
          AppTextField(
            key: const ValueKey('found-reply-text'),
            controller: _text,
            hint: inlineText(context, 'Write here', 'اینجا بنویسید'),
            lines: 3,
            maxLines: 8,
            autofocus: true,
            direction: text.isEmpty ? null : textDirectionOf(text),
          ),
          if (_error.isNotEmpty)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 8)),
              child: Text(
                _error,
                style: TextStyle(fontSize: context.text.label, color: scheme.error),
              ),
            ),
          SizedBox(height: context.space(12)),
          Row(
            children: [
              Expanded(
                child: Text(
                  inlineText(context, 'Public on $net, under your name', 'عمومی در $net و با نام شما'),
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
              ),
              Text(
                countOf(context, left),
                style: TextStyle(
                  fontSize: context.text.label,
                  fontWeight: context.weight(600),
                  color: left < 0 ? scheme.error : scheme.onSurfaceVariant,
                ),
              ),
              SizedBox(width: context.space(12)),
              FilledButton(
                key: const ValueKey('found-reply-send'),
                onPressed: _busy || text.isEmpty || left < 0 ? null : _send,
                child: _busy
                    ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                    : Text(widget.quote ? inlineText(context, 'Post', 'انتشار') : inlineText(context, 'Reply', 'پاسخ')),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
