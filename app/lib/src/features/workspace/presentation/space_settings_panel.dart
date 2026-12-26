import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/mini_tag.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/profile.dart';
import '../../../domain/models/space.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../../shared/widgets/backend_action_ui.dart';
import '../../conversation/presentation/widgets/new_room_dialog.dart';
import 'space_settings_dialogs.dart';
import 'space_settings_parts.dart';

/// The one settings panel of a workspace (space): profile & visibility,
/// stats, rooms, members & invites, usage & budget, and — as the very last
/// section — a danger zone to leave (non-owner) or delete (owner) the space.
/// The space's computer, memory and previews are tabs of its left panel.
class SpaceSettingsPanel extends StatefulWidget {
  const SpaceSettingsPanel({
    super.key,
    required this.dependencies,
    required this.space,
    this.onExit,
    this.onUpdated,
  });

  final AppDependencies dependencies;
  final Workspace space;

  /// Invoked after the space was left or deleted, so the caller can close the
  /// panel and switch away.
  final VoidCallback? onExit;

  /// Invoked after the space profile (name/description/visibility) changed.
  final ValueChanged<Workspace>? onUpdated;

  @override
  State<SpaceSettingsPanel> createState() => _SpaceSettingsPanelState();
}

class _SpaceSettingsPanelState extends State<SpaceSettingsPanel> {
  late Workspace _space = widget.space;
  SpaceProfile? _profile;
  List<Map<String, dynamic>> _members = const [];
  List<WorkspaceRoom> _rooms = const [];
  Map<String, dynamic> _usage = const {};

  /// The space's tools that each person connects with their own account,
  /// and whether the caller has connected theirs here.
  late final TextEditingController _name =
      TextEditingController(text: _space.name);
  late final TextEditingController _desc =
      TextEditingController(text: _space.description);
  late bool _public = _space.public;
  bool _loading = true;
  bool _busy = false;
  bool _dirty = false;

  String get _me =>
      widget.dependencies.sessionController.session?.accountId ?? '';

  bool get _isOwner =>
      _space.ownerId == _me || _space.role == 'owner' || _myRole == 'owner';

  /// Owners and admins may manage rooms, members and roles.
  bool get _canManage =>
      _isOwner || _space.role == 'admin' || _myRole == 'admin';

  @override
  void initState() {
    super.initState();
    _name.addListener(_markDirty);
    _desc.addListener(_markDirty);
    _load();
  }

  @override
  void dispose() {
    _name.removeListener(_markDirty);
    _desc.removeListener(_markDirty);
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  void _markDirty() {
    if (!mounted) return;
    setState(() => _dirty = _name.text.trim() != _space.name ||
        _desc.text.trim() != _space.description ||
        _public != _space.public);
  }

  void _setPublic(bool value) {
    setState(() => _public = value);
    _markDirty();
  }

  Future<void> _load() async {
    final deps = widget.dependencies;
    setState(() => _loading = true);
    try {
      final results = await Future.wait<Object>([
        deps.service.fetchSpaceProfile(_space.id),
        deps.service.fetchSpaceMembers(_space.id),
        deps.service.fetchRoomsForSpace(_space.id),
      ]);
      if (!mounted) return;
      final profile = results[0] as SpaceProfile;
      final members = results[1] as List<Map<String, dynamic>>;
      final rooms = results[2] as List<WorkspaceRoom>;
      final fresh = Workspace(
        id: _space.id,
        ownerId: profile.ownerId.isEmpty ? _space.ownerId : profile.ownerId,
        name: profile.name.isEmpty ? _space.name : profile.name,
        description: profile.description,
        public: profile.public,
        home: profile.home,
        role: _space.role,
        avatar: profile.avatar,
      );
      setState(() {
        _profile = profile;
        _members = members;
        _rooms = rooms;
        _space = fresh;
        _public = fresh.public;
        _name.text = fresh.name;
        _desc.text = fresh.description;
        _loading = false;
      });
      unawaited(_loadUsage());
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
      context.showMessage(context.l10n.couldNotLoadWorkspaceSettings);
    }
  }

  /// Loads the LLM token usage rollup (best-effort: a failure never blocks the
  /// rest of the panel).
  Future<void> _loadUsage() async {
    try {
      final usage =
          await widget.dependencies.service.fetchUsageSummary(_space.id);
      if (!mounted) return;
      setState(() => _usage = usage);
    } catch (_) {}
  }

  /// Sets the most credits the space may spend.
  Future<void> _setBudget() async {
    final body = await showBackendActionForm(context,
        namespace: 'finance',
        action: 'budget_set',
        initialBody: {'space': _space.id, 'cap': 0});
    if (body == null || !mounted) return;
    try {
      await widget.dependencies.service
          .invokeAction('finance', 'budget_set', body: body);
      if (mounted) context.showMessage(context.l10n.budgetSaved2);
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.budgetFailed(e));
    }
  }

  String get _myRole {
    for (final m in _members) {
      if (m['member_id'] == _me) return m['role'] as String? ?? '';
    }
    return _space.role;
  }

  Future<void> _save() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      context.showMessage(context.l10n.workspaceNameCannotBeEmpty);
      return;
    }
    setState(() => _busy = true);
    try {
      await widget.dependencies.service.updateSpace(
        _space.id,
        name: name == _space.name ? null : name,
        description: _desc.text.trim(),
        public: _public == _space.public ? null : _public,
      );
      if (!mounted) return;
      setState(() {
        _space = Workspace(
          id: _space.id,
          ownerId: _space.ownerId,
          name: name,
          description: _desc.text.trim(),
          public: _public,
          home: _space.home,
          role: _space.role,
          avatar: _space.avatar,
        );
        _dirty = false;
        _busy = false;
      });
      widget.onUpdated?.call(_space);
      context.showMessage(context.l10n.workspaceSettingsSaved);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.saveFailed(e));
    }
  }

  // ── rooms ────────────────────────────────────────────────────────────────

  Future<void> _createRoom() async {
    final room = await showAppDialog<NewRoom>(
      context: context,
      builder: (_) => const NewRoomDialog(),
    );
    if (room == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dependencies.service.createRoom(_space.id, room.name, '',
          purpose: room.purpose, icon: room.icon, color: room.color);
      final rooms =
          await widget.dependencies.service.fetchRoomsForSpace(_space.id);
      if (!mounted) return;
      setState(() {
        _rooms = rooms;
        _busy = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.createRoomFailed(e));
    }
  }

  Future<void> _deleteRoom(WorkspaceRoom room) async {
    final ok = await _confirm(
      title: context.l10n.delete5(room.name),
      message: context.l10n.thisDeletesTheRoomAndIts,
      confirmLabel: context.l10n.deleteRoom,
      destructive: true,
    );
    if (ok != true || !mounted) return;
    try {
      await widget.dependencies.service.deleteRoom(room.id);
      if (!mounted) return;
      setState(() => _rooms = _rooms.where((r) => r.id != room.id).toList());
      context.showMessage(context.l10n.roomDeleted);
    } catch (e) {
      if (!mounted) return;
      context.showMessage(context.l10n.deleteFailed(e));
    }
  }

  // ── members ──────────────────────────────────────────────────────────────

  Future<void> _invite() async {
    final invitee = await showAppDialog<AccountInvite>(
      context: context,
      builder: (_) => InviteDialog(dependencies: widget.dependencies),
    );
    if (invitee == null || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dependencies.service
          .inviteToSpace(_space.id, invitee.id, role: invitee.role);
      final members =
          await widget.dependencies.service.fetchSpaceMembers(_space.id);
      if (!mounted) return;
      setState(() {
        _members = members;
        _busy = false;
      });
      context.showMessage(context.l10n.invitedTo(invitee.handle, _space.name));
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.inviteFailed(e));
    }
  }

  Future<void> _setRole(Map<String, dynamic> member, String role) async {
    try {
      await widget.dependencies.service
          .setMemberRole(_space.id, member['member_id'] as String, role);
      if (!mounted) return;
      setState(() {
        _members = [
          for (final m in _members)
            if (m['member_id'] == member['member_id'])
              {...m, 'role': role}
            else
              m,
        ];
      });
      context.showMessage(context.l10n.roleUpdated);
    } catch (e) {
      if (!mounted) return;
      context.showMessage(context.l10n.roleUpdateFailed(e));
    }
  }

  Future<void> _removeMember(Map<String, dynamic> member) async {
    final handle = member['handle'] as String? ?? context.l10n.thisMember;
    final ok = await _confirm(
      title: context.l10n.remove4(handle),
      message: context.l10n.theyWillLoseAccessToAnd(_space.name),
      confirmLabel: context.l10n.removeMember,
      destructive: true,
    );
    if (ok != true || !mounted) return;
    try {
      await widget.dependencies.service
          .removeSpaceMember(_space.id, member['member_id'] as String);
      if (!mounted) return;
      setState(() => _members = _members
          .where((m) => m['member_id'] != member['member_id'])
          .toList());
      context.showMessage(context.l10n.removed(handle));
    } catch (e) {
      if (!mounted) return;
      context.showMessage(context.l10n.removeFailed(e));
    }
  }

  // ── danger zone (last) ───────────────────────────────────────────────────

  Future<void> _leave() async {
    final ok = await _confirm(
      title: context.l10n.leave2(_space.name),
      message:
          context.l10n.youWillLoseAccessToThis,
      confirmLabel: context.l10n.leaveWorkspace,
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dependencies.service.leaveSpace(_space.id);
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.youLeft(_space.name));
      widget.onExit?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.leaveFailed(e));
    }
  }

  Future<void> _delete() async {
    final ok = await _confirm(
      title: context.l10n.delete(_space.name),
      message:
          context.l10n.thisPermanentlyDeletesTheWorkspaceIts,
      confirmLabel: context.l10n.deleteWorkspace,
      destructive: true,
    );
    if (ok != true || !mounted) return;
    setState(() => _busy = true);
    try {
      await widget.dependencies.service.deleteSpace(_space.id);
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.wasDeleted(_space.name));
      widget.onExit?.call();
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      context.showMessage(context.l10n.deleteFailed(e));
    }
  }

  Future<bool?> _confirm({
    required String title,
    required String message,
    required String confirmLabel,
    required bool destructive,
  }) =>
      confirmAppAction(context,
          icon: destructive
              ? AppIcons.warning
              : AppIcons.circleQuestionMark,
          title: title,
          message: message,
          action: confirmLabel,
          destructive: destructive);

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return SafeArea(
        child: Column(children: [
      Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 14, 12, 4)),
          child: Row(children: [
            Expanded(
                child: Text(context.l10n.workspaceSettings,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: context.text.heading,
                        letterSpacing: -.3,
                        fontWeight: context.weight(700)))),
            if (_busy)
              Padding(
                  padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 8)),
                  child: const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))),
            IconButton.filledTonal(
                tooltip: context.l10n.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close)),
          ])),
      Expanded(
          child: _loading
              ? SkeletonPage(
                  padding: context.insets(const EdgeInsets.fromLTRB(20, 16, 20, 24)), stats: false)
              : LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth >= 720;
                  final general = [
                    _generalGroup(context),
                  ];
                  final lists = [
                    _roomsGroup(context),
                    _membersGroup(context),
                  ];
                  return SingleChildScrollView(
                      padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 28)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _hero(context),
                            SizedBox(height: context.space(8)),
                            if (wide)
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: Column(children: general)),
                                    SizedBox(width: context.space(20)),
                                    Expanded(child: Column(children: lists)),
                                  ])
                            else ...[...general, ...lists],
                            _usageGroup(context),
                            SizedBox(height: context.space(22)),
                            _dangerZone(context),
                          ]));
                })),
      if (_dirty && !_loading)
        Container(
          padding: context.insets(const EdgeInsets.fromLTRB(20, 10, 20, 12)),
          decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.outlineVariant))),
          child: Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: _busy ? null : _discard,
                    child: Text(context.l10n.discard))),
            SizedBox(width: context.space(12)),
            Expanded(
                child: FilledButton(
                    onPressed: _busy ? null : _save,
                    child: Text(context.l10n.saveChanges))),
          ]),
        ),
    ]));
  }

  /// Puts the edited fields back to what was last saved.
  void _discard() {
    _name.text = _space.name;
    _desc.text = _space.description;
    _setPublic(_space.public);
  }

  /// Sets or clears the workspace's picture (its owner and admins may).
  Future<void> _setAvatar(String fileId) async {
    await widget.dependencies.service.setSpaceAvatar(_space.id, fileId);
    if (!mounted) return;
    setState(() => _space = _space.withAvatar(fileId));
    widget.onUpdated?.call(_space);
  }

  // ── hero: picture, name, description, status, counts ─────────────────────

  Widget _hero(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final p = _profile;
    return Column(children: [
      SizedBox(height: context.space(8)),
      AvatarEditor(
        service: widget.dependencies.service,
        avatar: _space.avatar,
        initials: _space.initials,
        subject: context.l10n.workspacePicture,
        enabled: _canManage,
        onChanged: _setAvatar,
      ),
      SizedBox(height: context.space(14)),
      ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(children: [
            TextField(
              controller: _name,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.heading, fontWeight: context.weight(700)),
              decoration: InputDecoration(labelText: context.l10n.workspaceName),
            ),
            SizedBox(height: context.space(10)),
            TextField(
              controller: _desc,
              textAlign: TextAlign.center,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: context.l10n.description),
            ),
          ])),
      SizedBox(height: context.space(12)),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: context.space(8),
          runSpacing: context.space(8),
          children: [
            MiniTag(
                _public ? 'PUBLIC' : 'PRIVATE',
                _public
                    ? AppColors.successOf(context)
                    : colors.onSurfaceVariant),
            if (_space.home) MiniTag(context.l10n.home, AppColors.primaryOf(context)),
            MiniTag(context.l10n.owner2(_profile?.ownerHandle ?? ''),
                _isOwner ? AppColors.cyanOf(context) : colors.onSurfaceVariant),
            if (_myRole.isNotEmpty)
              MiniTag(
                  context.l10n.yourRole(context.l10n.dataLoose(_myRole)),
                  AppColors.warningOf(context)),
          ]),
      SizedBox(height: context.space(16)),
      p == null
          ? const SkeletonBox(height: 64)
          : StatsStrip(items: [
              (context.l10n.members, p.memberCount),
              (context.l10n.rooms, p.roomCount),
              (context.l10n.agents, p.agentCount),
              (context.l10n.posts, p.postCount),
              (context.l10n.files, p.fileCount),
            ]),
    ]);
  }

  // ── general ──────────────────────────────────────────────────────────────

  Widget _generalGroup(BuildContext context) {
    return SpaceSettingsGroup(
      label: context.l10n.overview,
      footer: _isOwner ? null : context.l10n.onlyTheWorkspaceOwnerCanChange,
      children: [
        SpaceSettingsRow(
          icon: AppIcons.globe,
          title: context.l10n.publicWorkspace,
          subtitle: context.l10n.anyoneCanDiscoverAndJoinPrivate,
          trailing: PackSwitch(value: _public, onChanged: _isOwner ? _setPublic : null),
        ),
      ],
    );
  }

  // ── rooms ────────────────────────────────────────────────────────────────

  Widget _roomsGroup(BuildContext context) {
    return SpaceSettingsGroup(
      label: context.l10n.rooms,
      empty: _rooms.isEmpty ? context.l10n.noRoomsYet : null,
      children: [
        for (final room in _rooms)
          SpaceSettingsRow(
            icon: AppIcons.hash,
            title: room.name,
            subtitle: room.topic.isEmpty ? null : room.topic,
            trailing: _canManage
                ? IconButton(
                    tooltip: context.l10n.deleteRoom,
                    visualDensity: VisualDensity.compact,
                    onPressed: _busy ? null : () => _deleteRoom(room),
                    icon: Icon(AppIcons.trash2, size: context.iconSize(18)),
                    color: AppColors.dangerOf(context))
                : null,
          ),
        if (_canManage)
          SpaceSettingsRow(
            icon: AppIcons.plus,
            title: context.l10n.newRoom,
            accent: true,
            onTap: _busy ? null : _createRoom,
          ),
      ],
    );
  }

  // ── members ──────────────────────────────────────────────────────────────

  Widget _membersGroup(BuildContext context) {
    final humanMembers = _members.where((m) => m['kind'] != 'bot').toList();
    return SpaceSettingsGroup(
      label: context.l10n.members,
      empty: humanMembers.isEmpty ? context.l10n.noMembersYetInviteSomeoneTo : null,
      children: [
        for (final m in humanMembers)
          MemberTile(
            member: m,
            isMe: m['member_id'] == _me,
            isOwner: (m['role'] as String? ?? '') == 'owner',
            canManage: _canManage,
            onRole: (role) => _setRole(m, role),
            onRemove: () => _removeMember(m),
          ),
        SpaceSettingsRow(
          icon: AppIcons.userRoundPlus,
          title: context.l10n.inviteMember,
          accent: true,
          onTap: _busy ? null : _invite,
        ),
      ],
    );
  }

  // ── LLM token usage (per room / per agent) ───────────────────────────────

  Widget _usageGroup(BuildContext context) {
    final rooms = _usage['rooms'] as List? ?? const [];
    final agents = _usage['agents'] as List? ?? const [];
    final totalIn = (_usage['total_in'] as num?)?.toInt() ?? 0;
    final totalOut = (_usage['total_out'] as num?)?.toInt() ?? 0;
    final totalCost = (_usage['total_cost'] as num?)?.toInt() ?? 0;
    return SpaceSettingsGroup(
      label: context.l10n.llmUsage,
      children: [
        SpaceSettingsRow(
          icon: AppIcons.zap,
          title: totalIn > 0 || totalOut > 0
              ? (totalCost > 0
                  ? context.l10n.tokensInOutCost('$totalIn', '$totalOut',
                      formatLedgerCredits(totalCost, exact: true))
                  : context.l10n.tokensInOut('$totalIn', '$totalOut'))
              : context.l10n.noTokenUsageYet,
          trailing: _canManage
              ? TextButton.icon(
                  onPressed: _busy ? null : _setBudget,
                  icon: Icon(AppIcons.filter, size: context.iconSize(17)),
                  label: Text(context.l10n.setBudget))
              : null,
        ),
        if (rooms.isNotEmpty)
          Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(14, 4, 14, 12)),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _usageBreakdown(context.l10n.perRoomChat, rooms),
                    SizedBox(height: context.space(14)),
                    _usageBreakdown(context.l10n.perAgent, agents),
                  ])),
      ],
    );
  }

  Widget _usageBreakdown(String label, List<dynamic> rows) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700))),
      SizedBox(height: context.space(6)),
      for (final row in rows)
        if (row is Map)
          Padding(
              padding: context.insets(const EdgeInsets.symmetric(vertical: 3)),
              child: Row(children: [
                Expanded(
                    child: Text(_usageLabel(row),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: context.text.small))),
                Text(
                  context.l10n.inOut2(_usageTokens(row, true), _usageTokens(row, false)),
                  style:
                      TextStyle(fontSize: context.text.small, color: colors.onSurfaceVariant),
                ),
                SizedBox(width: context.space(8)),
                Text('${row['requests'] ?? 0}×',
                    style: TextStyle(
                        fontSize: context.text.small, color: colors.onSurfaceVariant)),
              ])),
    ]);
  }

  String _usageLabel(Map<dynamic, dynamic> row) {
    final label = row['label'] as String? ?? '';
    final key = row['key'] as String? ?? '';
    if (label.isNotEmpty && label != '_') return label;
    return key == '_' ? context.l10n.workspace : context.l10n.room2;
  }

  int _usageTokens(Map<dynamic, dynamic> row, bool isIn) {
    final v = isIn ? row['tokens_in'] : row['tokens_out'];
    return (v as num?)?.toInt() ?? 0;
  }

  // ── danger zone (must stay the last section) ─────────────────────────────

  Widget _dangerZone(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: context.insets(const EdgeInsets.fromLTRB(18, 16, 18, 18)),
      decoration: BoxDecoration(
        color: AppColors.dangerOf(context).withValues(alpha: .06),
        borderRadius: context.corners(20),
        border: Border.all(color: AppColors.dangerOf(context).withValues(alpha: .35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(AppIcons.warning,
              color: AppColors.dangerOf(context), size: context.iconSize(20)),
          SizedBox(width: context.space(10)),
          Text(context.l10n.dangerZone,
              style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700))),
        ]),
        SizedBox(height: context.space(12)),
        if (_isOwner) ...[
          Text(
            context.l10n.deleteThisWorkspaceForeverAllRooms,
            style: TextStyle(fontSize: context.text.small, color: colors.onSurfaceVariant),
          ),
          SizedBox(height: context.space(14)),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.dangerOf(context),
                    foregroundColor: Colors.white),
                onPressed: _busy ? null : _delete,
                icon: Icon(AppIcons.trash2, size: context.iconSize(18)),
                label: Text(context.l10n.deleteWorkspace),
              )),
        ] else ...[
          Text(
            context.l10n.leaveThisWorkspaceYouWillLose,
            style: TextStyle(fontSize: context.text.small, color: colors.onSurfaceVariant),
          ),
          SizedBox(height: context.space(14)),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: AppColors.dangerOf(context),
                    foregroundColor: Colors.white),
                onPressed: _busy ? null : _leave,
                icon: Icon(AppIcons.logOut, size: context.iconSize(18)),
                label: Text(context.l10n.leaveWorkspace),
              )),
        ],
      ]),
    );
  }
}

// ── shared building blocks ──────────────────────────────────────────────────

/// Open the space settings panel as a responsive floating panel.
Future<void> showSpaceSettings(
  BuildContext context, {
  required AppDependencies dependencies,
  required Workspace space,
  VoidCallback? onExit,
  ValueChanged<Workspace>? onUpdated,
}) =>
    showFloatingPanel(
      context,
      SpaceSettingsPanel(
        dependencies: dependencies,
        space: space,
        onExit: onExit,
        onUpdated: onUpdated,
      ),
      maxWidth: 880,
      barrierLabel: context.l10n.workspaceSettings,
    );
