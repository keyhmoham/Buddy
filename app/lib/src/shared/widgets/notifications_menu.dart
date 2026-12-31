import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/when.dart';
import '../../core/utils/context_extensions.dart';
import '../../core/utils/error_text.dart';
import '../../data/repositories/my_places.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_sheet.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/panel_empty.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/segmented_tab_bar.dart';
import '../../design/widgets/sheet_body.dart';
import '../../design/widgets/skeleton.dart';
import '../../domain/models/app_notification.dart';
import '../../domain/models/invitation.dart';
import '../../domain/models/space.dart';
import '../navigation/app_paths.dart';
import '../navigation/app_routes.dart';
import '../notifications.dart';
import 'avatar.dart';

/// The way to the notifications from the top of a page, with how many are
/// unread.
class NotificationsBell extends ConsumerWidget {
  const NotificationsBell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => RoundAction(
    icon: AppIcons.bell,
    tooltip: context.l10n.notifications,
    count: ref.watch(unreadNotificationsProvider),
    onPressed: () => unawaited(AppRoutes.current.open(context, AppPaths.notifications())),
  );
}

/// The latest notifications; opening them marks them read. **All** has every
/// one, **Invites** the invitations to projects that wait for an answer. A
/// message leads to its space, an invitation to its tab.
class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key, this.tab = '', this.onTab});

  /// The tab it is on: [invites], or all of them for any other word.
  final String tab;

  /// The person went to another tab.
  final ValueChanged<String>? onTab;

  static const invites = 'invites';

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    // Not while building: the bell shows the count.
    unawaited(
      Future.microtask(() {
        if (mounted) ref.read(unreadNotificationsProvider.notifier).clear();
      }),
    );
  }

  /// Opens the space of [note], when the person is in it.
  Future<void> _open(AppNotification note) async {
    if (note.space.isEmpty) return;
    final spaces = await ref
        .read(mySpacesProvider.future)
        .then<List<Workspace>>((s) => s, onError: (_) => const <Workspace>[]);
    if (!mounted || !spaces.any((s) => s.id == note.space)) return;
    AppRoutes.current.go(context, AppPaths.space(note.space));
  }

  @override
  Widget build(BuildContext context) {
    final body = _NotificationsBody(tab: widget.tab, onTab: widget.onTab, onSelect: (note) => unawaited(_open(note)));
    return AppSheetScope.inBottomSheetOf(context)
        ? body
        : SafeArea(
            child: Padding(padding: context.insets(const EdgeInsets.only(top: 20)), child: body),
          );
  }
}

class _NotificationsBody extends ConsumerStatefulWidget {
  const _NotificationsBody({required this.tab, required this.onTab, required this.onSelect});
  final String tab;
  final ValueChanged<String>? onTab;
  final ValueChanged<AppNotification> onSelect;
  @override
  ConsumerState<_NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends ConsumerState<_NotificationsBody> {
  /// An answer to an invitation is on its way.
  bool _answering = false;

  late bool _invited = widget.tab == NotificationsPage.invites;

  @override
  void didUpdateWidget(_NotificationsBody old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _invited = widget.tab == NotificationsPage.invites;
  }

  void _show({required bool invites}) {
    setState(() => _invited = invites);
    widget.onTab?.call(invites ? NotificationsPage.invites : '');
  }

  Future<void> _answer(Invitation invitation, {required bool accept}) async {
    if (_answering) return;
    setState(() => _answering = true);
    try {
      await ref.read(invitationsProvider.notifier).answer(invitation, accept: accept);
    } catch (error) {
      if (mounted) {
        context.showMessage(context.l10n.couldnTOpen(errorText(error)));
      }
    }
    if (mounted) setState(() => _answering = false);
  }

  void _onNotificationTap(AppNotification note) {
    if (note.kind == 'invite') return _show(invites: true);
    widget.onSelect(note);
  }

  @override
  Widget build(BuildContext context) {
    final invitations = ref.watch(invitationsProvider);
    return SheetBody(
      inset: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
      top: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(context.l10n.notifications),
          SegmentedTabBar(
            labels: [context.l10n.all, appL10n.data('Invites')],
            counts: [0, invitations.value?.length ?? 0],
            width: double.infinity,
            selectedIndex: _invited ? 1 : 0,
            onTap: (i) => _show(invites: i == 1),
          ),
        ],
      ),
      // Only the open tab: two lists in one sheet would scroll together.
      body: KeyedSubtree(
        key: ValueKey(_invited),
        child: _invited ? _invites(context, invitations) : _all(context, invitations),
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
          accept: n.kind == 'invite' && (invitations.value?.isNotEmpty ?? false) ? () => _show(invites: true) : null,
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
      for (final r in rows) _InviteRow(r, onAnswer: _answering ? null : (accept) => _answer(r, accept: accept)),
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
      leading: AppAvatar(spaceName, avatar: invitation.picture),
      title: inlineText(context, 'Invited to $spaceName', 'دعوت به $spaceName'),
      titleLines: 2,
      subtitle: Text(
        [if (from.isNotEmpty) inlineText(context, 'From $from', 'از طرف $from'), if (when.isNotEmpty) when].join(' · '),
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
          RowButton(label: context.l10n.accept, onPressed: answer == null ? null : () => answer(true)),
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
    final title = note.title.isEmpty ? 'Tooti' : note.title;
    return AppRow(
      leading: AppAvatar(title),
      title: title,
      titleDirection: scriptDirectionOf(title),
      mark: note.read
          ? null
          : Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
            ),
      subtitle: Text(
        note.body,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        textDirection: scriptDirectionOf(note.body),
        style: AppRow.subtitleStyle(context),
      ),
      time: accept == null ? agoOf(context, note.createdAt) : '',
      end: accept == null ? null : RowButton(label: context.l10n.accept, onPressed: accept),
      onTap: onTap,
    );
  }
}
