import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../core/l10n/when.dart';
import '../../core/utils/active_timer.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/design_palette.dart';
import '../../design/widgets/app_sheet.dart';
import '../../design/widgets/docked_panel.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/page_tiles.dart';
import '../../design/widgets/panel_empty.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/segmented_tab_bar.dart';
import '../../design/widgets/skeleton.dart';
import '../../domain/models/app_notification.dart';
import '../app_dependencies.dart';
import 'avatar.dart';

/// The way to the notifications from the top of a page, with how many are
/// unread.
class NotificationsBell extends StatefulWidget {
  const NotificationsBell({
    super.key,
    required this.dependencies,
    this.onOpenSpace,
  });

  final AppDependencies dependencies;
  final ValueChanged<String>? onOpenSpace;

  @override
  State<NotificationsBell> createState() => _NotificationsBellState();
}

class _NotificationsBellState extends State<NotificationsBell> {
  int _unread = 0;
  Timer? _poll;

  @override
  void initState() {
    super.initState();
    _poll = ActiveTimer.periodic(const Duration(seconds: 10), (_) => _load());
    unawaited(_load());
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final page = await widget.dependencies.service.fetchNotifications(
        limit: 1,
      );
      if (mounted && page.unread != _unread) {
        setState(() => _unread = page.unread);
      }
    } catch (_) {}
  }

  Future<void> _open() async {
    setState(() => _unread = 0);
    await showNotificationsMenu(
      context,
      widget.dependencies,
      onOpenSpace: widget.onOpenSpace,
    );
    if (mounted) unawaited(_load());
  }

  @override
  Widget build(BuildContext context) => RoundAction(
    icon: AppIcons.bell,
    tooltip: context.l10n.notifications,
    count: _unread,
    onPressed: _open,
  );
}

/// Opens the latest notifications. On desktop it is a full-height sheet stuck
/// to the leading edge; on phones it is a bottom sheet.
/// Opening it marks them read. The sheet is tabbed: **All** for notifications,
/// **Invites** for pending project invitations. Tapping a message notification
/// opens its space through [onOpenSpace] (by name); tapping an invite
/// notification switches to the Invites tab.
Future<void> showNotificationsMenu(
  BuildContext context,
  AppDependencies dependencies, {
  ValueChanged<String>? onOpenSpace,
}) async {
  final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
  final AppNotification? picked;
  if (compact) {
    picked = await showAppSheet<AppNotification>(
      context,
      Builder(
        builder: (sheetContext) => _NotificationsBody(
          dependencies: dependencies,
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
            dependencies: dependencies,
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
    final spaces = await dependencies.service.fetchSpaces();
    for (final sp in spaces) {
      if (sp.id == picked.space) return open(sp.name);
    }
  } catch (_) {}
}

class _NotificationsBody extends StatefulWidget {
  const _NotificationsBody({required this.dependencies, required this.onSelect});
  final AppDependencies dependencies;
  final ValueChanged<AppNotification> onSelect;
  @override
  State<_NotificationsBody> createState() => _NotificationsBodyState();
}

class _NotificationsBodyState extends State<_NotificationsBody> {
  List<AppNotification>? items;
  bool failed = false;

  List<Map<String, dynamic>>? invites;
  bool invitesFailed = false;
  bool invitesBusy = false;

  /// 0 = All, 1 = Invites.
  int tab = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadInvites();
  }

  Future<void> _load() async {
    final service = widget.dependencies.service;
    try {
      final page = await service.fetchNotifications();
      if (!mounted) return;
      setState(() => items = page.items);
      // Seen now: the unread marks stay for this look, then clear.
      if (page.unread > 0) await service.markNotificationsRead();
    } catch (_) {
      if (mounted) setState(() => failed = true);
    }
  }

  Future<void> _loadInvites() async {
    try {
      final raw = await widget.dependencies.service.invokeAction(
        'spaces',
        'invitations_list',
      );
      if (!mounted) return;
      final map = raw is Map
          ? Map<String, dynamic>.from(raw)
          : const <String, dynamic>{};
      final rows = map['invitations'];
      setState(() {
        invites = rows is List
            ? [
                for (final e in rows)
                  if (e is Map) Map<String, dynamic>.from(e),
              ]
            : const <Map<String, dynamic>>[];
        invitesFailed = false;
      });
    } catch (_) {
      if (mounted) {
        setState(() {
          invitesFailed = true;
          invites = const [];
        });
      }
    }
  }

  Future<void> _inviteAction(String action, String invitationId) async {
    if (invitesBusy) return;
    setState(() => invitesBusy = true);
    try {
      await widget.dependencies.service.invokeAction(
        'spaces',
        action,
        body: {'invitation': invitationId},
      );
      if (!mounted) return;
      await _loadInvites();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.l10n.couldnTOpen(error))),
      );
    } finally {
      if (mounted) setState(() => invitesBusy = false);
    }
  }

  void _onNotificationTap(AppNotification note) {
    if (note.kind == 'invite') {
      setState(() => tab = 1);
      return;
    }
    widget.onSelect(note);
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(context.l10n.notifications),
        SegmentedTabBar(
          labels: [context.l10n.all, appL10n.data('Invites')],
          counts: [0, invites?.length ?? 0],
          width: double.infinity,
          selectedIndex: tab,
          onTap: (i) => setState(() => tab = i),
        ),
        Flexible(
          child: IndexedStack(
            index: tab,
            sizing: StackFit.expand,
            children: [_all(context), _invites(context)],
          ),
        ),
      ],
    ),
  );

  Widget _all(BuildContext context) {
    final list = items;
    if (failed) {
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
          accept: n.kind == 'invite' && (invites?.isNotEmpty ?? false)
              ? () => setState(() => tab = 1)
              : null,
        ),
    ]);
  }

  Widget _invites(BuildContext context) {
    final rows = invites;
    if (invitesFailed) {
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
          invite: r,
          image: Avatars.of(r['space_avatar']),
          busy: invitesBusy,
          onDecline: () => _inviteAction('invitation_decline', '${r['id'] ?? ''}'),
          onAccept: () => _inviteAction('invitation_accept', '${r['id'] ?? ''}'),
        ),
    ]);
  }

  Widget _card(List<Widget> rows) => ListView(
    padding: context.insets(const EdgeInsets.only(top: 12, bottom: 24)),
    children: [ListCard(children: rows)],
  );
}

class _InviteRow extends StatelessWidget {
  const _InviteRow({
    required this.invite,
    required this.image,
    required this.busy,
    required this.onDecline,
    required this.onAccept,
  });

  final Map<String, dynamic> invite;
  final ImageProvider? image;
  final bool busy;
  final VoidCallback onDecline;
  final VoidCallback onAccept;

  @override
  Widget build(BuildContext context) {
    String of(Object? map, String key) => map is Map ? '${map[key] ?? ''}' : '';
    String first(List<Object?> all) =>
        [for (final v in all) '${v ?? ''}'].firstWhere((v) => v.isNotEmpty, orElse: () => '');
    final name = first([of(invite['space'], 'name'), invite['space_name'], context.l10n.project]);
    final from = first([invite['inviter_handle'], of(invite['inviter'], 'handle')]);
    final when = agoOf(context, DateTime.tryParse('${invite['created_at'] ?? ''}'));
    return AppRow(
      leading: AvatarFace(
        size: context.metrics.avatar,
        borderRadius: context.corners(16),
        backgroundColor: Colors.transparent,
        foregroundImage: image,
        onImageError: image == null ? null : (_, _) {},
        child: LetterTile(name),
      ),
      title: inlineText(context, 'Invited to $name', 'دعوت به $name'),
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
            iconSize: context.iconSize(20),
            tooltip: context.l10n.decline,
            onPressed: busy ? null : onDecline,
          ),
          RowButton(
            label: context.l10n.accept,
            onPressed: busy ? null : onAccept,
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
      leading: LetterTile(title),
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
