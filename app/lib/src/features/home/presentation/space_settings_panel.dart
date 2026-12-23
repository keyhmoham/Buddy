import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/formatting/billing_units.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/theme_chrome.dart';
import '../../../core/theme/theme_roles.dart';
import '../../../core/theme/theme_surface.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/models/profile.dart';
import '../../../data/models/space.dart';
import '../../../shared/widgets/app_form.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../../../shared/widgets/backend_action_ui.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/mini_tag.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../assistant/assistant.dart';
import '../../rooms/presentation/widgets/new_room_dialog.dart';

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
      builder: (_) => _InviteDialog(dependencies: widget.dependencies),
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
              ? Icons.warning_amber_rounded
              : Icons.help_outline_rounded,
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
          padding: const EdgeInsetsDirectional.fromSTEB(20, 14, 12, 4),
          child: Row(children: [
            Expanded(
                child: Text(context.l10n.workspaceSettings,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 22,
                        letterSpacing: -.3,
                        fontWeight: FontWeight.w800))),
            if (_busy)
              const Padding(
                  padding: EdgeInsetsDirectional.only(end: 8),
                  child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2))),
            IconButton.filledTonal(
                tooltip: context.l10n.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close_rounded)),
          ])),
      Expanded(
          child: _loading
              ? const SkeletonPage(
                  padding: EdgeInsets.fromLTRB(20, 16, 20, 24), stats: false)
              : LayoutBuilder(builder: (context, box) {
                  final wide = box.maxWidth >= 720;
                  final general = [
                    _generalGroup(context),
                    _agentsGroup(context),
                  ];
                  final lists = [
                    _roomsGroup(context),
                    _membersGroup(context),
                  ];
                  return SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _hero(context),
                            const SizedBox(height: 8),
                            if (wide)
                              Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(child: Column(children: general)),
                                    const SizedBox(width: 20),
                                    Expanded(child: Column(children: lists)),
                                  ])
                            else ...[...general, ...lists],
                            _usageGroup(context),
                            const SizedBox(height: 22),
                            _dangerZone(context),
                          ]));
                })),
      if (_dirty && !_loading)
        Container(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
          decoration: BoxDecoration(
              color: colors.surface,
              border: Border(top: BorderSide(color: colors.outlineVariant))),
          child: Row(children: [
            Expanded(
                child: OutlinedButton(
                    onPressed: _busy ? null : _discard,
                    child: Text(context.l10n.discard))),
            const SizedBox(width: 12),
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
      const SizedBox(height: 8),
      AvatarEditor(
        service: widget.dependencies.service,
        avatar: _space.avatar,
        initials: _space.initials,
        subject: context.l10n.workspacePicture,
        enabled: _canManage,
        onChanged: _setAvatar,
      ),
      const SizedBox(height: 14),
      ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 460),
          child: Column(children: [
            TextField(
              controller: _name,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
              decoration: InputDecoration(labelText: context.l10n.workspaceName),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _desc,
              textAlign: TextAlign.center,
              minLines: 1,
              maxLines: 4,
              decoration: InputDecoration(labelText: context.l10n.description),
            ),
          ])),
      const SizedBox(height: 12),
      Wrap(
          alignment: WrapAlignment.center,
          spacing: 8,
          runSpacing: 8,
          children: [
            MiniTag(
                _public ? 'PUBLIC' : 'PRIVATE',
                _public
                    ? AppColors.successOf(context)
                    : colors.onSurfaceVariant),
            if (_space.home) MiniTag('HOME', AppColors.primaryOf(context)),
            MiniTag(context.l10n.owner2(_profile?.ownerHandle ?? ''),
                _isOwner ? AppColors.cyanOf(context) : colors.onSurfaceVariant),
            if (_myRole.isNotEmpty)
              MiniTag(
                  context.l10n.yourRole(context.l10n.dataLoose(_myRole)),
                  AppColors.warningOf(context)),
          ]),
      const SizedBox(height: 16),
      p == null
          ? const SkeletonBox(height: 64)
          : _StatsStrip(items: [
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
    return _Group(
      label: context.l10n.overview,
      footer: _isOwner ? null : context.l10n.onlyTheWorkspaceOwnerCanChange,
      children: [
        _Row(
          icon: Icons.public_rounded,
          title: context.l10n.publicWorkspace,
          subtitle: context.l10n.anyoneCanDiscoverAndJoinPrivate,
          trailing: Switch(value: _public, onChanged: _isOwner ? _setPublic : null),
        ),
      ],
    );
  }

  Widget _agentsGroup(BuildContext context) {
    return _Group(
      label: context.l10n.agents,
      children: [
        _Row(
          icon: Icons.smart_toy_outlined,
          title: context.l10n.agents,
          subtitle: context.l10n.responsibilitiesDemonstrationsTheComputerIts,
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => openPanel(
              context,
              ProjectAgentsPanel(
                  dependencies: widget.dependencies,
                  space: _space.id,
                  title: _space.name)),
        ),
      ],
    );
  }

  // ── rooms ────────────────────────────────────────────────────────────────

  Widget _roomsGroup(BuildContext context) {
    return _Group(
      label: context.l10n.rooms,
      empty: _rooms.isEmpty ? context.l10n.noRoomsYet : null,
      children: [
        for (final room in _rooms)
          _Row(
            icon: Icons.tag_rounded,
            title: room.name,
            subtitle: room.topic.isEmpty ? null : room.topic,
            trailing: _canManage
                ? IconButton(
                    tooltip: context.l10n.deleteRoom,
                    visualDensity: VisualDensity.compact,
                    onPressed: _busy ? null : () => _deleteRoom(room),
                    icon: const Icon(Icons.delete_outline_rounded, size: 18),
                    color: AppColors.dangerOf(context))
                : null,
          ),
        if (_canManage)
          _Row(
            icon: Icons.add_rounded,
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
    return _Group(
      label: context.l10n.members,
      empty: humanMembers.isEmpty ? context.l10n.noMembersYetInviteSomeoneTo : null,
      children: [
        for (final m in humanMembers)
          _MemberTile(
            member: m,
            isMe: m['member_id'] == _me,
            isOwner: (m['role'] as String? ?? '') == 'owner',
            canManage: _canManage,
            onRole: (role) => _setRole(m, role),
            onRemove: () => _removeMember(m),
          ),
        _Row(
          icon: Icons.person_add_alt_1_rounded,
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
    return _Group(
      label: context.l10n.llmUsage,
      children: [
        _Row(
          icon: Icons.bolt_rounded,
          title: totalIn > 0 || totalOut > 0
              ? (totalCost > 0
                  ? context.l10n.tokensInOutCost('$totalIn', '$totalOut',
                      formatLedgerCredits(totalCost, exact: true))
                  : context.l10n.tokensInOut('$totalIn', '$totalOut'))
              : context.l10n.noTokenUsageYet,
          trailing: _canManage
              ? TextButton.icon(
                  onPressed: _busy ? null : _setBudget,
                  icon: const Icon(Icons.tune_rounded, size: 17),
                  label: Text(context.l10n.setBudget))
              : null,
        ),
        if (rooms.isNotEmpty)
          Padding(
              padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _usageBreakdown(context.l10n.perRoomChat, rooms),
                    const SizedBox(height: 14),
                    _usageBreakdown(context.l10n.perAgent, agents),
                  ])),
      ],
    );
  }

  Widget _usageBreakdown(String label, List<dynamic> rows) {
    final colors = Theme.of(context).colorScheme;
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label,
          style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6),
      for (final row in rows)
        if (row is Map)
          Padding(
              padding: const EdgeInsets.symmetric(vertical: 3),
              child: Row(children: [
                Expanded(
                    child: Text(_usageLabel(row),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 12))),
                Text(
                  context.l10n.inOut2(_usageTokens(row, true), _usageTokens(row, false)),
                  style:
                      TextStyle(fontSize: 11, color: colors.onSurfaceVariant),
                ),
                const SizedBox(width: 8),
                Text('${row['requests'] ?? 0}×',
                    style: TextStyle(
                        fontSize: 10, color: colors.onSurfaceVariant)),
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
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
      decoration: BoxDecoration(
        color: AppColors.dangerOf(context).withValues(alpha: .06),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.dangerOf(context).withValues(alpha: .35)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Icon(Icons.warning_amber_rounded,
              color: AppColors.dangerOf(context), size: 20),
          const SizedBox(width: 10),
          Text(context.l10n.dangerZone,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900)),
        ]),
        const SizedBox(height: 12),
        if (_isOwner) ...[
          Text(
            context.l10n.deleteThisWorkspaceForeverAllRooms,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: ThemeChrome.glassFill(
                        context, AppColors.dangerOf(context)),
                    foregroundColor: Colors.white),
                onPressed: _busy ? null : _delete,
                icon: const Icon(Icons.delete_forever_rounded, size: 18),
                label: Text(context.l10n.deleteWorkspace),
              )),
        ] else ...[
          Text(
            context.l10n.leaveThisWorkspaceYouWillLose,
            style: TextStyle(fontSize: 12, color: colors.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: ThemeChrome.glassFill(
                        context, AppColors.dangerOf(context)),
                    foregroundColor: Colors.white),
                onPressed: _busy ? null : _leave,
                icon: const Icon(Icons.logout_rounded, size: 18),
                label: Text(context.l10n.leaveWorkspace),
              )),
        ],
      ]),
    );
  }
}

// ── shared building blocks ──────────────────────────────────────────────────

class _Group extends StatelessWidget {
  const _Group({
    required this.label,
    required this.children,
    this.footer,
    this.empty,
  });

  final String label;
  final List<Widget> children;
  final String? footer;

  /// Shown above the rows when the list has no entries yet.
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, bottom: 6),
            child: Text(label.toUpperCase(),
                style: TextStyle(
                    fontSize: 11,
                    letterSpacing: .8,
                    fontWeight: FontWeight.w800,
                    color: colors.onSurfaceVariant))),
        GlassSurface(
          borderRadius: BorderRadius.circular(AppShape.cardOf(context)),
          child: Column(children: [
            if (empty != null)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(empty!,
                          style: TextStyle(
                              fontSize: 12, color: colors.onSurfaceVariant)))),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    indent: 56,
                    color: colors.outlineVariant.withValues(alpha: .6)),
              children[i],
            ],
          ]),
        ),
        if (footer != null)
          Padding(
              padding: const EdgeInsetsDirectional.only(start: 6, top: 6),
              child: Text(footer!,
                  style:
                      TextStyle(fontSize: 11, color: colors.onSurfaceVariant))),
      ]),
    );
  }
}

/// One line of a [_Group]: a small icon well, title, optional subtitle and a
/// trailing widget; tappable when [onTap] is given.
class _Row extends StatelessWidget {
  const _Row({
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.accent = false,
  });

  final String title;
  final IconData? icon;
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lead = leading ??
        Container(
          width: 32,
          height: 32,
          decoration: ShapeDecoration(
              color: ThemeRoles.wellFill(context),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(11))),
          child: Icon(icon, size: 18, color: ThemeRoles.wellInk(context)),
        );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          lead,
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: TextStyle(
                        fontSize: 14,
                        fontWeight: accent ? FontWeight.w800 : FontWeight.w700,
                        color: accent ? colors.primary : null)),
                if (subtitle != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!,
                          style: TextStyle(
                              fontSize: 11.5,
                              height: 1.3,
                              color: colors.onSurfaceVariant))),
              ])),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
  }
}

/// The workspace's counts in one compact strip.
class _StatsStrip extends StatelessWidget {
  const _StatsStrip({required this.items});

  final List<(String, int)> items;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration:
          context.surfaceDecoration(SurfaceRole.card, radius: AppShape.inner),
      child: Row(children: [
        for (final (label, value) in items)
          Expanded(
              child: Column(children: [
            Text('$value',
                style: const TextStyle(
                    fontSize: 20, letterSpacing: -.4, fontWeight: FontWeight.w800)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant)),
          ])),
      ]),
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({
    required this.member,
    required this.isMe,
    required this.isOwner,
    required this.canManage,
    required this.onRole,
    required this.onRemove,
  });

  final Map<String, dynamic> member;
  final bool isMe;
  final bool isOwner;
  final bool canManage;
  final ValueChanged<String> onRole;
  final VoidCallback onRemove;

  String get _handle => member['handle'] as String? ?? 'user';
  String get _role => member['role'] as String? ?? 'member';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final roleColor = switch (_role) {
      'owner' => AppColors.cyanOf(context),
      'admin' => AppColors.warningOf(context),
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
    return _Row(
      leading: AppAvatar(_handle.isEmpty ? '?' : _handle[0].toUpperCase(),
          color: colors.primary,
          radius: 16,
          avatar: '${member['avatar'] ?? ''}',
          identity: '${member['id'] ?? member['account_id'] ?? ''}'),
      title: '@$_handle',
      subtitle: null,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (isMe) ...[
          MiniTag('YOU', AppColors.primaryOf(context)),
          const SizedBox(width: 6),
        ],
        MiniTag(_role.toUpperCase(), roleColor),
        if (canManage && !isOwner && !isMe)
          AppPopupMenuButton<String>(
            tooltip: context.l10n.manageMember,
            onSelected: (value) {
              if (value == 'remove') {
                onRemove();
              } else {
                onRole(value);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'member', child: Text(context.l10n.setAsMember)),
              PopupMenuItem(
                  value: 'admin', child: Text(context.l10n.setAsAdmin)),
              PopupMenuItem(
                  value: 'guest', child: Text(context.l10n.setAsGuest)),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'remove',
                child: Text(context.l10n.removeFromWorkspace,
                    style: TextStyle(color: AppColors.dangerOf(context))),
              ),
            ],
          ),
      ]),
    );
  }
}

/// Result of the invite dialog.
class AccountInvite {
  const AccountInvite(
      {required this.id, required this.handle, this.role = 'member'});
  final String id;
  final String handle;
  final String role;
}

class _InviteDialog extends StatefulWidget {
  const _InviteDialog({required this.dependencies});
  final AppDependencies dependencies;
  @override
  State<_InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<_InviteDialog> {
  final controller = TextEditingController();
  List<Map<String, dynamic>> _results = const [];
  bool _searching = false;
  String? _inviteeId;
  String _role = 'member';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _searching = true);
    try {
      final users =
          await widget.dependencies.service.searchUsers(query.trim(), limit: 8);
      if (!mounted) return;
      setState(() {
        _results = users
            .map((u) => {'id': u.id, 'handle': u.handle, 'avatar': u.avatar})
            .toList();
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.inviteToWorkspace),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: controller,
            autofocus: true,
            onChanged: _search,
            decoration: InputDecoration(
                labelText: context.l10n.searchByHandle,
                prefixIcon: const Icon(Icons.search_rounded)),
          ),
          const SizedBox(height: 14),
          if (_searching)
            const SkeletonList(itemCount: 2, padding: EdgeInsets.zero)
          else if (_results.isNotEmpty)
            ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView(shrinkWrap: true, children: [
                  for (final user in _results)
                    RadioListTile<String>(
                      dense: true,
                      value: user['id'] as String,
                      groupValue: _inviteeId,
                      onChanged: (v) => setState(() => _inviteeId = v),
                      title: Text('@${user['handle']}',
                          style: const TextStyle(fontSize: 13)),
                      secondary: AppAvatar(
                          '${user['handle'] ?? '?'}'.isEmpty
                              ? '?'
                              : '${user['handle']}'[0].toUpperCase(),
                          color: Theme.of(context).colorScheme.primary,
                          radius: 14,
                          avatar: '${user['avatar'] ?? ''}',
                          identity: '${user['id'] ?? ''}'),
                    ),
                ])),
          const SizedBox(height: 6),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 8,
            children: [
              const Text('Role: ', style: TextStyle(fontSize: 12)),
              for (final role in const ['member', 'admin', 'guest'])
                ChoiceChip(
                  label: Text(role, style: const TextStyle(fontSize: 11)),
                  selected: _role == role,
                  onSelected: (_) => setState(() => _role = role),
                ),
            ],
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: _inviteeId == null
              ? null
              : () {
                  final user = _results.firstWhere((u) => u['id'] == _inviteeId,
                      orElse: () => const {});
                  Navigator.pop(
                      context,
                      AccountInvite(
                          id: _inviteeId!,
                          handle: user['handle'] as String? ?? '',
                          role: _role));
                },
          child: Text(context.l10n.sendInvite),
        ),
      ],
    );
  }
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
  });
  final String title;
  final String label;
  final String confirmLabel;
  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
          },
          decoration: InputDecoration(labelText: widget.label),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: () {
            final v = controller.text.trim();
            if (v.isNotEmpty) Navigator.pop(context, v);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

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
