import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/when.dart';
import '../../core/utils/context_extensions.dart';
import '../../data/providers.dart';
import '../../data/repositories/my_places.dart';
import '../../design/customization/app_style.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_sheet.dart';
import '../../design/widgets/docked_panel.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/panel_empty.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/segmented_tab_bar.dart';
import '../../design/widgets/skeleton.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/models/invitation.dart';
import '../notifications.dart';
import 'avatar.dart';

/// The way to the notifications from the top of a page, with how many are
/// unread.
class NotificationsBell extends ConsumerWidget {
  const NotificationsBell({super.key, this.onOpenSpace});
  final ValueChanged<String>? onOpenSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoundAction(
    icon: AppIcons.bell,
    tooltip: context.l10n.notifications,
    count: ref.watch(unreadNotificationsProvider),
    onPressed: () {
      ref.read(unreadNotificationsProvider.notifier).clear();
      unawaited(showNotificationsMenu(context, onOpenSpace: onOpenSpace));
    },
  );
}

/// Opens the latest notifications. On desktop it is a full-height sheet stuck
/// to the leading edge; on phones it is a bottom sheet.
/// Opening it marks them read. The sheet is tabbed: **All** for notifications,
/// **Invites** for pending project invitations. Tapping a message notification
/// opens its space through [onOpenSpace] (by name); tapping an invite
/// notification switches to the Invites tab.
Future<void> showNotificationsMenu(
  BuildContext context, {
  ValueChanged<String>? onOpenSpace,
}) async {
  final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
  final AppNotification? picked;
  if (compact) {
    picked = await showAppSheet<AppNotification>(
      context,
      Builder(
        builder: (sheetContext) => _NotificationsBody(
          onSelect: (n) => Navigator.pop(sheetContext, n),
        ),
      ),
      // Two thirds of the screen, and all of it when pulled up.
      heightFactor: 2 / 3,
      fullScreen: false,
    );
  } else {
    picked = await showDockedPanel<AppNotification>(
      context: context,
      width: 400,
      edge: DockedEdge.leading,
      barrierLabel: context.l10n.closeNotifications,
      builder: (panelContext) => SafeArea(
        child: Padding(
          padding: context.insets(const EdgeInsets.only(top: 20)),
          child: _NotificationsBody(
            onSelect: (n) => Navigator.pop(panelContext, n),
          ),
        ),
      ),
    );
  }
  if (picked == null || !context.mounted) return;
  final open = onOpenSpace;
  if (open == null || picked.space.isEmpty) return;
  try {
    final spaces = await context.read(mySpacesProvider.future);
    for (final sp in spaces) {
      if (sp.id == picked.space) return open(sp.name);
    }
  } catch (_) {}
}

class _NotificationsBody extends ConsumerStatefulWidget {
  const _NotificationsBody({required this.onSelect});
  final ValueChanged<AppNotification> onSelect;
  @override
  ConsumerState<_NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends ConsumerState<_NotificationsBody> {
  /// An answer to an invitation is on its way.
  bool _answering = false;

  /// 0 = All, 1 = Invites.
  int _tab = 0;

  Future<void> _answer(Invitation invitation, {required bool accept}) async {
    if (_answering) return;
    setState(() => _answering = true);
    try {
      await ref.read(invitationsProvider.notifier).answer(invitation, accept: accept);
    } catch (error) {
      if (mounted) {
        context.showMessage(context.l10n.couldnTOpen(error));
      }
    }
    if (mounted) setState(() => _answering = false);
  }

  void _onNotificationTap(AppNotification note) {
    if (note.kind == 'invite') return setState(() => _tab = 1);
    widget.onSelect(note);
  }

  @override
  Widget build(BuildContext context) {
    final invitations = ref.watch(invitationsProvider);
    return Padding(
    padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(context.l10n.notifications),
        SegmentedTabBar(
          labels: [context.l10n.all, appL10n.data('Invites')],
          counts: [0, invitations.value?.length ?? 0],
          width: double.infinity,
          selectedIndex: _tab,
          onTap: (i) => setState(() => _tab = i),
        ),
        Flexible(
          child: IndexedStack(
            index: _tab,
            sizing: StackFit.expand,
            children: [_all(context, invitations), _invites(context, invitations)],
          ),
        ),
      ],
    ),
  );
  }

  Widget _all(BuildContext context, AsyncValue<List<Invitation>> invitations) {
    final read = ref.watch(notificationsProvider), list = read.value;
    if (read.hasError) {
      return PanelEmpty(
        icon: AppIcons.cloudOff,
        title: context.l10n.couldNotLoad,
        message: context.l10n.notificationsCouldNotBeLoadedTry,
      );
    }
    if (list == null) return const SkeletonList(itemCount: 4);
    if (list.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.bell,
        title: context.l10n.youReAllCaughtUp,
        message: context.l10n.newMentionsInvitesAndRepliesWill,
      );
    }
    return _card([
      for (final n in list)
        _NotificationRow(
          n,
          onTap: () => _onNotificationTap(n),
          // An invitation is answered where it is read.
          accept: n.kind == 'invite' && (invitations.value?.isNotEmpty ?? false)
              ? () => setState(() => _tab = 1)
              : null,
        ),
    ]);
  }

  Widget _invites(BuildContext context, AsyncValue<List<Invitation>> invitations) {
    final rows = invitations.value;
    if (invitations.hasError) {
      return PanelEmpty(
        icon: AppIcons.cloudOff,
        title: context.l10n.couldNotLoad,
        message: context.l10n.invitationsCouldNotBeLoadedTry,
      );
    }
    if (rows == null) return const SkeletonList(itemCount: 3);
    if (rows.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.mailCheck,
        title: context.l10n.noInvitations,
        message: context.l10n.newProjectInvitationsWillAppearHere,
      );
    }
    return _card([
      for (final r in rows)
        _InviteRow(
          r,
          onAnswer: _answering ? null : (accept) => _answer(r, accept: accept),
        ),
    ]);
  }

  Widget _card(List<Widget> rows) => ListView(
    padding: context.insets(const EdgeInsets.only(top: 12, bottom: 24)),
    children: [ListCard(children: rows)],
  );
}

class _InviteRow extends StatelessWidget {
  const _InviteRow(this.invitation, {required this.onAnswer});
  final Invitation invitation;

  /// Null while an answer is on its way.
  final ValueChanged<bool>? onAnswer;

  @override
  Widget build(BuildContext context) {
    final Invitation(:spaceName, :from) = invitation;
    final when = agoOf(context, invitation.at), answer = onAnswer;
    return AppRow(
      leading: AppAvatar(spaceName, image: Avatars.of(invitation.picture)),
      title: inlineText(context, 'Invited to $spaceName', 'دعوت به $spaceName'),
      titleLines: 2,
      subtitle: Text(
        [
          if (from.isNotEmpty) inlineText(context, 'From $from', 'از طرف $from'),
          if (when.isNotEmpty) when,
        ].join(' · '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: AppRow.subtitleStyle(context),
      ),
      end: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoundAction(
            icon: AppIcons.close,
            iconSize: 20,
            tooltip: context.l10n.decline,
            onPressed: answer == null ? null : () => answer(false),
          ),
          RowButton(
            label: context.l10n.accept,
            onPressed: answer == null ? null : () => answer(true),
          ),
        ],
      ),
    );
  }
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow(this.note, {required this.onTap, this.accept});
  final AppNotification note;
  final VoidCallback onTap;
  final VoidCallback? accept;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final title = note.title.isEmpty ? 'Buddy' : note.title;
    return AppRow(
      leading: AppAvatar(title),
      title: title,
      titleDirection: scriptDirectionOf(title),
      mark: note.read
          ? null
          : Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                color: p.accent,
                shape: BoxShape.circle,
              ),
            ),
      subtitle: Text(
        note.body,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textDirection: scriptDirectionOf(note.body),
        style: AppRow.subtitleStyle(context),
      ),
      time: accept == null ? agoOf(context, note.createdAt) : '',
      end: accept == null
          ? null
          : RowButton(label: context.l10n.accept, onPressed: accept),
      onTap: onTap,
    );
  }
}
