import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import 'found_actions.dart';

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
    if (done || !can.contains(FoundActs.quote) || found.source.login.isEmpty) {
      return actions.act(context, found, FoundActs.repost);
    }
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
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                  child: Icon(icon, size: context.iconSize(19), color: c),
                ),
                if (n > 0)
                  Padding(
                    padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 6)),
                    child: ExcludeSemantics(
                      child: Text(
                        shortCount(context, n),
                        style: TextStyle(
                          fontSize: context.text.label,
                          fontWeight: on ? context.weight(700) : FontWeight.w400,
                          color: c,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      );
    }

    final liked = deeds.did(found, FoundActs.like), reposted = deeds.did(found, FoundActs.repost);
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 6)),
      child: Row(
        children: [
          Expanded(
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: one(
                FoundActs.reply,
                AppIcons.chat,
                inlineText(context, 'Reply', 'پاسخ'),
                can.contains(FoundActs.reply)
                    ? () => unawaited(_reply(context))
                    : () => FoundActions.say(
                        context,
                        inlineText(context, 'Its author limits who can reply.', 'نویسنده پاسخ دادن را محدود کرده است.'),
                      ),
              ),
            ),
          ),
          if (can.contains(FoundActs.repost))
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: one(
                  FoundActs.repost,
                  AppIcons.repeat,
                  inlineText(context, 'Repost', 'بازنشر'),
                  () => unawaited(_repost(context, reposted)),
                  on: reposted,
                ),
              ),
            ),
          if (can.contains(FoundActs.like))
            Expanded(
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: one(
                  FoundActs.like,
                  liked ? AppIcons.heartFilled : AppIcons.heart,
                  inlineText(context, 'Like', 'پسندیدن'),
                  () => unawaited(actions.act(context, found, FoundActs.like)),
                  on: liked,
                  color: scheme.error,
                ),
              ),
            ),
          if (can.contains(FoundActs.delete))
            one(
              FoundActs.delete,
              AppIcons.trash2,
              inlineText(context, 'Delete', 'حذف'),
              () => unawaited(actions.act(context, found, FoundActs.delete)),
            ),
        ],
      ),
    );
  }
}

class _RepostSheet extends StatelessWidget {
  const _RepostSheet();

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(8, 0, 8, 16)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        ListTile(
          leading: const Icon(AppIcons.repeat),
          title: Text(inlineText(context, 'Repost', 'بازنشر')),
          onTap: () => Navigator.of(context).pop(FoundActs.repost),
        ),
        ListTile(
          leading: const Icon(AppIcons.quote),
          title: Text(inlineText(context, 'Quote with your own words', 'نقل با نوشته‌ی خودتان')),
          onTap: () => Navigator.of(context).pop(FoundActs.quote),
        ),
      ],
    ),
  );
}
