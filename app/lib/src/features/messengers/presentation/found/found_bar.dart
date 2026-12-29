import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/action_list.dart';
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
    final pick = await showActions<String>(context, [
      (value: FoundActs.repost, icon: AppIcons.repeat, label: inlineText(context, 'Repost', 'بازنشر'), danger: false),
      (
        value: FoundActs.quote,
        icon: AppIcons.quote,
        label: inlineText(context, 'Quote with your own words', 'نقل با نوشته‌ی خودتان'),
        danger: false,
      ),
    ]);
    if (pick == null || !context.mounted) return;
    pick == FoundActs.quote ? await _reply(context, quote: true) : await actions.act(context, found, FoundActs.repost);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final deeds = actions.search.deeds;
    final can = found.hit.can;
    Widget one(String act, IconData icon, String label, VoidCallback onTap, {bool on = false, Color? color}) =>
        FoundAct(
          key: ValueKey('found-$act-${found.hit.id}'),
          icon: icon,
          label: label,
          count: act == FoundActs.delete ? 0 : deeds.count(found, act),
          toggles: act == FoundActs.like || act == FoundActs.repost,
          on: on,
          color: color,
          onTap: onTap,
        );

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
          if (can.contains(FoundActs.save)) SaveAct(found: found, actions: actions),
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

/// One thing to do with a post: its icon, and how many did it.
class FoundAct extends StatelessWidget {
  const FoundAct({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.count = 0,
    this.toggles = false,
    this.on = false,
    this.color,
    this.countBelow = false,
  });
  final IconData icon;
  final String label;
  final int count;

  /// The number goes under the icon, so that the icons of a list stand in one line whatever their numbers.
  final bool countBelow;

  /// It can be done and taken back.
  final bool toggles;
  final bool on;

  /// What it takes when it is done; the accent by default.
  final Color? color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final c = on ? (color ?? scheme.primary) : scheme.onSurfaceVariant;
    return Semantics(
      button: true,
      toggled: toggles ? on : null,
      label: label,
      child: InkWell(
        customBorder: context.style.shapeOf(context.corners(20)),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 44),
          child: Flex(
            direction: countBelow ? Axis.vertical : Axis.horizontal,
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: countBelow ? MainAxisAlignment.center : MainAxisAlignment.start,
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                child: Icon(icon, size: context.iconSize(20), color: c),
              ),
              if (count > 0)
                Padding(
                  padding: context.insetsDirectional(EdgeInsetsDirectional.only(end: countBelow ? 0 : 6)),
                  child: ExcludeSemantics(
                    child: Text(
                      shortCount(context, count),
                      style: TextStyle(
                        fontSize: countBelow ? context.text.small : context.text.label,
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
}

/// Keeps a post among the person's saved ones at the network.
class SaveAct extends StatelessWidget {
  const SaveAct({super.key, required this.found, required this.actions});
  final FoundAt found;
  final FoundActions actions;

  @override
  Widget build(BuildContext context) {
    final on = actions.search.deeds.did(found, FoundActs.save);
    return FoundAct(
      key: ValueKey('found-save-${found.hit.id}'),
      icon: on ? AppIcons.bookmarkFilled : AppIcons.bookmark,
      label: inlineText(context, 'Save', 'ذخیره'),
      toggles: true,
      on: on,
      onTap: () => unawaited(actions.act(context, found, FoundActs.save)),
    );
  }
}
