import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../domain/models/room_work.dart';
import '../../../../shared/agui/agui.dart';
import '../room_work.dart';

/// Above the composer, only when the room's agents need the person: the
/// answers to the question an agent asked (AG-UI Question — same HITL widgets
/// as in-chat surfaces), or the run that did not finish, to run again.
class RoomWorkNeeds extends ConsumerWidget {
  const RoomWorkNeeds(
      {super.key,
      required this.place,
      required this.onAnswer,
      required this.onRunAgain});

  final RoomPlace place;
  final void Function(AgentQuestion question, String answer) onAnswer;
  final void Function(WorkEntry failed) onRunAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final work = ref.watch(roomWorkProvider(place)), does = ref.read(roomWorkProvider(place).notifier);
    final q = work.questions.isEmpty ? null : work.questions.first;
    final row = q != null
        ? _answers(context, q)
        : work.interrupted != null
            ? _notice(context,
                icon: AppIcons.circlePause,
                color: AppColors.warningOf(context),
                text: context.l10n.wasInterrupted(work.interrupted!.botName),
                action: context.l10n.retry,
                onAction: () => does.resume(work.interrupted!),
                onDismiss: () => does.dismiss(work.interrupted!.runId))
            : work.failure != null
                ? _notice(context,
                    icon: AppIcons.circleAlert,
                    color: Theme.of(context).colorScheme.error,
                    text: work.failure!.error.isEmpty
                        ? context.l10n.couldnTFinish(work.failure!.botName)
                        : context.l10n.couldnTFinish2(work.failure!.botName, work.failure!.error),
                    action: work.failure!.prompt.trim().isEmpty
                        ? null
                        : context.l10n.runAgain,
                    onAction: () => onRunAgain(work.failure!),
                    onDismiss: () => does.dismiss(work.failure!.runId))
                : null;
    if (row == null) return const SizedBox.shrink();
    return Padding(padding: context.insets(const EdgeInsets.only(bottom: 6)), child: row);
  }

  Widget _answers(BuildContext context, AgentQuestion q) {
    final scheme = Theme.of(context).colorScheme;
    final options = q.options;
    return Material(
      color: context.surfaceColor(SurfaceRole.inset),
      shape: context.style.shapeOf(context.corners(16)),
      child: Padding(
        padding: context.insets(const EdgeInsets.fromLTRB(12, 10, 12, 8)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(children: [
              Icon(AppIcons.reply, size: context.iconSize(16), color: scheme.primary),
              SizedBox(width: context.space(6)),
              Expanded(
                child: Text(
                    context.l10n.answer(q.agent),
                    style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                        color: scheme.onSurfaceVariant)),
              ),
            ]),
            SizedBox(height: context.space(8)),
            // The question itself is the agent's message in the thread, and
            // a typed answer goes through the composer: only its choices
            // are offered here.
            if (options.isNotEmpty)
              AgUiChoices(
                options: options,
                onSelect: (value) => onAnswer(q, value),
              ),
            Align(
                alignment: AlignmentDirectional.centerStart,
                child: TextButton(
                  style: TextButton.styleFrom(
                      visualDensity: VisualDensity.compact,
                      padding: EdgeInsets.zero),
                  onPressed: () => onAnswer(q,
                      context.l10n.useReasonablePlaceholdersForNowAnd),
                  child: Text(context.l10n.usePlaceholdersForNow,
                      style: TextStyle(fontSize: context.text.small)),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _notice(BuildContext context,
      {required IconData icon,
      required Color color,
      required String text,
      String? action,
      required VoidCallback onAction,
      required VoidCallback onDismiss}) {
    return Row(children: [
      Icon(icon, size: context.iconSize(16), color: color),
      SizedBox(width: context.space(6)),
      Expanded(
          child: Text(text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: context.text.small))),
      if (action != null)
        TextButton(
            style: TextButton.styleFrom(visualDensity: VisualDensity.compact),
            onPressed: onAction,
            child: Text(action)),
      IconButton(
          tooltip: context.l10n.dismiss,
          visualDensity: VisualDensity.compact,
          iconSize: context.iconSize(16),
          onPressed: onDismiss,
          icon: const Icon(AppIcons.close)),
    ]);
  }
}

/// The room's work: what is running and waiting now, then what ran. What an
/// agent is doing is shown in the thread and Stop is the composer's; here a
/// waiting request can be dropped and a failed one run again.
Future<void> showRoomWork(BuildContext context, RoomPlace place,
        {void Function(WorkEntry failed)? onRunAgain, VoidCallback? onHide}) =>
    showFloatingPanel(
      context,
      RoomWorkPanel(place: place, onRunAgain: onRunAgain, onHide: onHide),
      maxWidth: 520,
      barrierLabel: context.l10n.closeWork,
    );

class RoomWorkPanel extends ConsumerWidget {
  const RoomWorkPanel({super.key, required this.place, this.onRunAgain, this.onHide});
  final RoomPlace place;

  /// Puts the Work entry away from the chat's menu until there is something new (null: it is not offered).
  final VoidCallback? onHide;
  final void Function(WorkEntry failed)? onRunAgain;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
          final work = ref.watch(roomWorkProvider(place)), does = ref.read(roomWorkProvider(place).notifier);
          final scheme = Theme.of(context).colorScheme;
          final now = [...work.live, ...work.queued];
          final done = [
            for (final e in work.history)
              if (e.kind != 'accepted') e
          ];
          Widget heading(String text) => Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(8, 16, 8, 4)),
              child: Text(text, style: SectionTitle.styleOf(context)));
          return PanelScaffold(
            header: PanelHeader(
              icon: AppIcons.history,
              title: context.l10n.work,
              subtitle: context.l10n.whatTheRoomSAgentsAre,
              inlineActions: true,
              actions: [
                if (onHide != null)
                  IconButton(
                    tooltip: context.l10n.hideWork,
                    onPressed: () {
                      onHide!();
                      Navigator.of(context).maybePop();
                    },
                    icon: const Icon(AppIcons.eyeOff),
                  ),
              ],
              onClose: () => Navigator.of(context).maybePop(),
            ),
            body: ListView(
                padding: context.insets(const EdgeInsets.only(bottom: 24)),
                children: [
                  if (now.isEmpty && done.isEmpty)
                    Padding(
                        padding: context.insets(const EdgeInsets.all(32)),
                        child: Center(
                            child: Text(context.l10n.noAgentHasWorkedInThis,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: scheme.onSurfaceVariant)))),
                  if (now.isNotEmpty) heading(inlineText(context, 'Now', 'اکنون')),
                  for (final r in now) _run(context, does, r),
                  if (done.isNotEmpty) heading(inlineText(context, 'Earlier', 'پیش از این')),
                  for (final e in done) _entry(context, e),
                ]),
          );
  }

  Widget _run(BuildContext context, RoomWorkNotifier does, WorkRun r) {
    final (icon, label) = switch (r.status) {
      'queued' => (AppIcons.clock, appL10n.data('Waiting')),
      'blocked' => (AppIcons.circlePause, appL10n.data('Interrupted')),
      _ => (AppIcons.refreshCw, appL10n.data('Working')),
    };
    return ListTile(
      contentPadding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
      leading: Icon(icon, color: r.blocked ? AppColors.warningOf(context) : null),
      title:
          Text(r.botName, style: TextStyle(fontWeight: context.weight(700))),
      subtitle: Text(
          [
            label,
            if (r.startedAt != null)
              formatWorkDuration(DateTime.now().difference(r.startedAt!)),
            if (r.prompt.isNotEmpty) _clip(r.prompt),
          ].join(' · '),
          maxLines: 2,
          overflow: TextOverflow.ellipsis),
      trailing: switch (r.status) {
        'queued' => TextButton(
            onPressed: () => does.stop(r), child: Text(context.l10n.remove)),
        'blocked' => TextButton(
            onPressed: () => does.resume(r), child: Text(context.l10n.retry)),
        _ => null,
      },
    );
  }

  Widget _entry(BuildContext context, WorkEntry e) {
    final scheme = Theme.of(context).colorScheme;
    final (icon, color, label) = switch (e.kind) {
      'done' => (AppIcons.circleCheck, AppColors.successOf(context), appL10n.data('Done')),
      'failed' => (AppIcons.circleAlert, scheme.error, appL10n.data('Failed')),
      'cancelled' => (
          AppIcons.circleStop,
          scheme.onSurfaceVariant,
          appL10n.data('Stopped')
        ),
      _ => (AppIcons.circle, scheme.onSurfaceVariant, e.kind),
    };
    return ListTile(
      contentPadding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
      leading: Icon(icon, color: color),
      title:
          Text(e.botName, style: TextStyle(fontWeight: context.weight(700))),
      subtitle: Text(
          [
            label,
            if (e.durationMs > 0)
              formatWorkDuration(Duration(milliseconds: e.durationMs)),
            _when(e.at),
            if (e.prompt.isNotEmpty) _clip(e.prompt),
            if (e.error.isNotEmpty) e.error,
          ].join(' · '),
          maxLines: 3,
          overflow: TextOverflow.ellipsis),
      trailing: e.failed && onRunAgain != null && e.prompt.trim().isNotEmpty
          ? TextButton(
              onPressed: () {
                Navigator.of(context).pop();
                onRunAgain!(e);
              },
              child: Text(context.l10n.runAgain))
          : null,
    );
  }

  static String _clip(String s) {
    final t = s.trim().replaceAll(RegExp(r'\s+'), ' ');
    return '“${t.length > 90 ? '${t.substring(0, 90)}…' : t}”';
  }

  static String _when(DateTime at) {
    final d = DateTime.now().difference(at);
    if (d.inMinutes < 1) return appL10n.justNow;
    if (d.inHours < 1) return appL10n.minAgo(d.inMinutes);
    if (d.inDays < 1) return appL10n.hAgo2(d.inHours);
    return appL10n.dAgo(d.inDays);
  }
}

/// 4 s, 2 min 5 s, 1 h 3 min.
String formatWorkDuration(Duration d) =>
    appDigits(_formatWorkDurationText(d));

String _formatWorkDurationText(Duration d) {
  if (d.inSeconds < 60) return '${d.inSeconds.clamp(0, 59)} s';
  if (d.inMinutes < 60) {
    final s = d.inSeconds % 60;
    return s == 0 ? '${d.inMinutes} min' : appL10n.minS(d.inMinutes, s);
  }
  return appL10n.hMin2(d.inHours, d.inMinutes % 60);
}

/// The prompt commands that match what is being typed at the start of the
/// message (`/`, `/b`, …), to pick one with a tap.
class PromptCommandSuggestions extends StatelessWidget {
  const PromptCommandSuggestions(
      {super.key, required this.typed, required this.onPick, this.extra = const [], this.showDefaults = true});
  final String typed;
  final ValueChanged<PromptCommand> onPick;

  /// More commands, listed first (a bot's), and whether the prompt commands are listed too.
  final List<PromptCommand> extra;
  final bool showDefaults;

  static bool matches(String text) => RegExp(r'^/[a-zA-Z0-9_]*$').hasMatch(text);

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = [
      for (final c in [...extra, if (showDefaults) ...promptCommands])
        if (c.command.toLowerCase().startsWith(typed.toLowerCase())) c
    ];
    if (shown.isEmpty) return const SizedBox.shrink();
    return ConstrainedBox(
      constraints: const BoxConstraints(maxHeight: 232),
      child: ListView(shrinkWrap: true, padding: EdgeInsets.zero, children: [
      for (final c in shown)
        ListTile(
          dense: true,
          visualDensity: VisualDensity.compact,
          leading: Text(c.command,
              style: TextStyle(
                  fontWeight: context.weight(700),
                  color: scheme.primary,
                  fontFamily: 'monospace')),
          title: Text(c.title.isEmpty ? c.description : c.title,
              style: TextStyle(fontWeight: context.weight(700))),
          subtitle: c.title.isEmpty ? null : Text(c.description, style: TextStyle(fontSize: context.text.small)),
          onTap: () => onPick(c),
        ),
    ]));
  }
}
