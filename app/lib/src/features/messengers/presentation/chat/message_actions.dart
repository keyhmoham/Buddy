import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_sheet.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../domain/models/reaction_choices.dart';
import '../../../../shared/widgets/reaction_picker.dart';
import 'media_view.dart';
import 'people_names.dart';
import 'timeline.dart';

enum MessageActionKind { react, reply, copy, edit, delete, select, askAgent, details }

class MessageChoice {
  const MessageChoice(this.kind, {this.emoji = ''});
  final MessageActionKind kind;
  final String emoji;
}

/// The sheet a long-press opens: quick reactions on top (only the ones the network allows),
/// then what can be done to this message. What the network cannot do is not offered, and
/// edit and delete are offered only inside the window the bridge states.
Future<MessageChoice?> showMessageActions(
  BuildContext context, {
  required BridgedMessage message,
  required BridgedChat chat,
  required bool canAskAgent,
  Future<ReactionChoices>? reactionChoices,
  DateTime? now,
}) {
  final caps = chat.caps;
  final canEdit = canEditNow(message, caps, now: now);
  final canDelete = canDeleteNow(message, caps, now: now);
  final mine = {for (final r in message.reactions) if (r.mine) r.key};
  return showAppSheet<MessageChoice>(
    context,
    _ActionsSheet(
      message: message,
      reactions: caps.reaction && !message.redacted ? reactionChoices ?? Future.value(ReactionChoices.fromCaps(caps)) : null,
      mine: mine,
      reply: caps.reply && !message.redacted,
      copy: !message.redacted && (message.body.isNotEmpty || message.poll != null),
      edit: canEdit,
      delete: canDelete,
      askAgent: canAskAgent && !message.redacted,
    ),
    isScrollControlled: true,
  );
}

class _ActionsSheet extends StatelessWidget {
  const _ActionsSheet({required this.message, required this.reactions, required this.mine, required this.reply, required this.copy, required this.edit, required this.delete, required this.askAgent});
  final BridgedMessage message;
  final Future<ReactionChoices>? reactions;
  final Set<String> mine;
  final bool reply, copy, edit, delete, askAgent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget tile(IconData icon, String label, MessageActionKind kind, {String? subtitle, Color? color, Key? key}) => ListTile(
          key: key,
          leading: Icon(icon, color: color),
          title: Text(label, style: TextStyle(color: color)),
          subtitle: subtitle == null ? null : Text(subtitle),
          onTap: () => Navigator.pop(context, MessageChoice(kind)),
        );
    return SafeArea(
      child: SingleChildScrollView(
        // Above the keyboard while an emoji is searched for.
        padding: EdgeInsets.only(bottom: context.space(AppSpacing.sm) + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xs)),
            child: Align(
              alignment: AlignmentDirectional.centerStart,
              child: Text(previewOf(message), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: context.text.label)),
            ),
          ),
          if (reactions case final choices?)
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.sm, vertical: AppSpacing.xs)),
              child: ReactionPicker(choices: choices, mine: mine, onPick: (e) => Navigator.pop(context, MessageChoice(MessageActionKind.react, emoji: e))),
            ),
          const Divider(height: 1),
          if (reply) tile(AppIcons.reply, context.l10n.reply, MessageActionKind.reply, key: const ValueKey('act-reply')),
          if (copy) tile(AppIcons.copy, context.l10n.copy, MessageActionKind.copy, key: const ValueKey('act-copy')),
          if (edit) tile(AppIcons.pencil, context.l10n.edit, MessageActionKind.edit, key: const ValueKey('act-edit')),
          tile(AppIcons.circleCheck, context.l10n.select, MessageActionKind.select, key: const ValueKey('act-select')),
          if (askAgent) tile(AppIcons.spark, context.l10n.askAnAgentAboutThis, MessageActionKind.askAgent, subtitle: context.l10n.onlyYouSeeTheAnswer, key: const ValueKey('ask-about-this')),
          tile(AppIcons.info, context.l10n.details, MessageActionKind.details, key: const ValueKey('act-details')),
          if (delete) tile(AppIcons.trash2, context.l10n.delete2, MessageActionKind.delete, color: scheme.error, key: const ValueKey('act-delete')),
        ]),
      ),
    );
  }
}

/// Who sent a message, when, and who reacted how.
Future<void> showMessageDetails(BuildContext context, BridgedMessage m, String platformName) => showAppSheet<void>(
      context,
      SafeArea(
        child: SingleChildScrollView(
          padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
            Text(context.l10n.messageDetails, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700))),
            SizedBox(height: context.space(AppSpacing.sm)),
            _row(context, appL10n.data('From'), m.sender.me ? appL10n.data('You') : senderLabel(m, null, appL10n.data('Unknown'))),
            _row(context, appL10n.data('Sent'), '${dayLabel(m.at)} · ${clock(m.at)}'),
            _row(context, appL10n.data('Network'), platformName),
            if (m.edited) _row(context, appL10n.data('Edited'), appL10n.data('Yes')),
            if (m.media != null && humanSize(m.media!.size).isNotEmpty) _row(context, appL10n.data('Size'), humanSize(m.media!.size)),
            if (m.reactions.isNotEmpty) ...[
              SizedBox(height: context.space(AppSpacing.sm)),
              Text(context.l10n.reactions, style: Theme.of(context).textTheme.labelLarge),
              for (final r in m.reactions) _reactionRow(context, r),
            ],
          ]),
        ),
      ),
    );

/// Who reacted with one emoji.
Future<void> showReactionPeople(BuildContext context, BridgedReaction r) => showAppSheet<void>(
      context,
      SafeArea(
        child: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.xs, AppSpacing.lg, AppSpacing.lg)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [_reactionRow(context, r)]),
        ),
      ),
    );

Widget _reactionRow(BuildContext context, BridgedReaction r) {
  final scheme = Theme.of(context).colorScheme;
  final String who;
  if (r.by.isEmpty) {
    who = r.mine && r.count == 1 ? context.l10n.you : '${r.count} ${r.count == 1 ? 'person' : 'people'}${r.mine ? ', including you' : ''}';
  } else {
    who = r.by.join(', ') + (r.count > r.by.length ? ' and ${r.count - r.by.length} more' : '');
  }
  return Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
    child: Row(children: [
      Text(r.key, style: TextStyle(fontSize: context.text.heading)),
      SizedBox(width: context.space(AppSpacing.sm)),
      Expanded(child: Text(who, style: TextStyle(color: scheme.onSurface))),
    ]),
  );
}

Widget _row(BuildContext context, String k, String v) => Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 3)),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 84, child: Text(k, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant))),
        Expanded(child: Text(v)),
      ]),
    );
