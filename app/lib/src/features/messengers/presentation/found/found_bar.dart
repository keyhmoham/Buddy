import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_find.dart';
import '../network_mark.dart';
import 'found_actions.dart';
import 'found_sheets.dart';
import 'network_search.dart';
import '../../../../design/theme/shapes.dart';

/// What the person can do with a post, with its counts: answer, repost or quote, like, and delete one of their own.
class FoundPostBar extends StatelessWidget {
  const FoundPostBar({super.key, required this.found, required this.actions, required this.onReplied});
  final FoundAt found;
  final FoundActions actions;
  final ValueChanged<Found> onReplied;

  Future<void> _reply(BuildContext context, {bool quote = false}) async {
    final mine = await actions.reply(context, found, quote: quote);
    if (mine != null && !quote) onReplied(mine);
  }

  Future<void> _repost(BuildContext context, bool done) async {
    final can = found.hit.can;
    if (done || !can.contains(FoundActs.quote) || found.source.login.isEmpty) return actions.act(context, found, FoundActs.repost);
    final pick = await showAppSheet<String>(context, const _RepostSheet());
    if (pick == null || !context.mounted) return;
    pick == FoundActs.quote ? await _reply(context, quote: true) : await actions.act(context, found, FoundActs.repost);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final deeds = actions.search.deeds;
    final can = found.hit.can;
    Widget one(String act, IconData icon, String label, VoidCallback onTap, {bool on = false, Color? color}) {
      final c = on ? (color ?? scheme.primary) : scheme.onSurfaceVariant;
      final n = act == FoundActs.delete ? 0 : deeds.count(found, act);
      return Semantics(
        button: true,
        toggled: act == FoundActs.like || act == FoundActs.repost ? on : null,
        label: label,
        child: InkWell(
          key: ValueKey('found-$act-${found.hit.id}'),
          customBorder: context.style.shapeOf(context.corners(20)),
          onTap: onTap,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 40, minWidth: 48),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Padding(padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)), child: Icon(icon, size: context.iconSize(19), color: c)),
              if (n > 0) Padding(padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 6)), child: ExcludeSemantics(child: Text(shortCount(context, n), style: TextStyle(fontSize: context.text.label, fontWeight: on ? context.weight(700) : FontWeight.w400, color: c)))),
            ]),
          ),
        ),
      );
    }

    final liked = deeds.did(found, FoundActs.like), reposted = deeds.did(found, FoundActs.repost);
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 6)),
      child: Row(children: [
        Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: one(FoundActs.reply, AppIcons.chat, inlineText(context, 'Reply', 'پاسخ'), can.contains(FoundActs.reply) ? () => unawaited(_reply(context)) : () => FoundActions.say(context, inlineText(context, 'Its author limits who can reply.', 'نویسنده پاسخ دادن را محدود کرده است.'))))),
        if (can.contains(FoundActs.repost)) Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: one(FoundActs.repost, AppIcons.repeat, inlineText(context, 'Repost', 'بازنشر'), () => unawaited(_repost(context, reposted)), on: reposted))),
        if (can.contains(FoundActs.like)) Expanded(child: Align(alignment: AlignmentDirectional.centerStart, child: one(FoundActs.like, liked ? AppIcons.heartFilled : AppIcons.heart, inlineText(context, 'Like', 'پسندیدن'), () => unawaited(actions.act(context, found, FoundActs.like)), on: liked, color: scheme.error))),
        if (can.contains(FoundActs.delete)) one(FoundActs.delete, AppIcons.trash2, inlineText(context, 'Delete', 'حذف'), () => unawaited(actions.act(context, found, FoundActs.delete))),
      ]),
    );
  }
}

class _RepostSheet extends StatelessWidget {
  const _RepostSheet();

  @override
  Widget build(BuildContext context) => Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 16)),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(leading: const Icon(AppIcons.repeat), title: Text(inlineText(context, 'Repost', 'بازنشر')), onTap: () => Navigator.of(context).pop(FoundActs.repost)),
          ListTile(leading: const Icon(AppIcons.quote), title: Text(inlineText(context, 'Quote with your own words', 'نقل با نوشته‌ی خودتان')), onTap: () => Navigator.of(context).pop(FoundActs.quote)),
        ]),
      );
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
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, mainAxisSize: MainAxisSize.min, children: [
        Text(widget.quote ? inlineText(context, 'Quote ${isolated(h.title)}', 'نقل از ${isolated(h.title)}') : inlineText(context, 'Reply to ${isolated(h.title)}', 'پاسخ به ${isolated(h.title)}'), maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700))),
        if (body.isNotEmpty) Padding(padding: context.insets(const EdgeInsets.only(top: 6)), child: Text(body, textDirection: textDirectionOf(body), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant))),
        SizedBox(height: context.space(12)),
        TextField(
          key: const ValueKey('found-reply-text'),
          controller: _text,
          autofocus: true,
          minLines: 3,
          maxLines: 8,
          textDirection: text.isEmpty ? null : textDirectionOf(text),
          decoration: InputDecoration(hintText: inlineText(context, 'Write here', 'اینجا بنویسید')),
        ),
        if (_error.isNotEmpty) Padding(padding: context.insets(const EdgeInsets.only(top: 8)), child: Text(_error, style: TextStyle(fontSize: context.text.label, color: scheme.error))),
        SizedBox(height: context.space(12)),
        Row(children: [
          Expanded(child: Text(inlineText(context, 'Public on $net, under your name', 'عمومی در $net و با نام شما'), style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant))),
          Text(countOf(context, left), style: TextStyle(fontSize: context.text.label, fontWeight: context.weight(600), color: left < 0 ? scheme.error : scheme.onSurfaceVariant)),
          SizedBox(width: context.space(12)),
          FilledButton(
            key: const ValueKey('found-reply-send'),
            onPressed: _busy || text.isEmpty || left < 0 ? null : _send,
            child: _busy ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2)) : Text(widget.quote ? inlineText(context, 'Post', 'انتشار') : inlineText(context, 'Reply', 'پاسخ')),
          ),
        ]),
      ]),
    );
  }
}
