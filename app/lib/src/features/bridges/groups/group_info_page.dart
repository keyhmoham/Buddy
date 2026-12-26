import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/cache/read_cache.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/cached_image.dart';
import '../../../core/network/messenger_api.dart';
import '../../../core/theme/app_spacing.dart';
import '../../explore/explore_text.dart';
import '../../../data/models/messenger.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../shared/widgets/app_form.dart';
import '../../../shared/widgets/app_inputs.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../../shared/widgets/page_app_bar.dart';
import '../../../shared/widgets/sky_ui.dart';
import '../chat/attachments.dart';
import '../chat/message_bubble.dart' show senderColor;
import 'new_group_page.dart' show AvatarPicker, pickGroupPicture;
import 'people_picker.dart';
import '../profile/profile_page.dart';
import '../profile/profile_widgets.dart';

/// What the group page returns when the person left the group, so the chat under it closes too.
const leftGroup = 'left';

/// A group: its name, picture and topic, who is in it, and what the person may do about it.
///
/// Nothing is offered that the person cannot do: what they may change is their power in the room
/// (an admin of the group, or anyone where the group lets everyone) and then only what the
/// network's bridge takes from this app. The gateway works that out; this page only draws it.
/// A change goes to the network and the page says what the network answered.
class GroupInfoPage extends StatefulWidget {
  const GroupInfoPage({super.key, required this.repo, required this.api, required this.chatId, required this.platform, this.pickPicture, this.onMessage});
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final MessengerPlatform? platform;
  final AvatarPicker? pickPicture;

  /// Opens the direct chat a member's profile made ("Message").
  final Future<void> Function(String chatId)? onMessage;

  @override
  State<GroupInfoPage> createState() => _GroupInfoPageState();
}

class _GroupInfoPageState extends State<GroupInfoPage> {
  GroupDetails? _group;
  BridgedProfile? _profile;
  String _error = '';
  bool _busy = false;

  /// Finding a member: the names listed here as the person types, and all of the group's on the network when they press search.
  final _find = TextEditingController();
  List<GroupMember> _found = const [];
  String _foundNext = '', _findError = '';
  bool _finding = false, _asked = false;
  int _findRun = 0;

  /// A group small enough to see at a glance needs no search.
  static const _searchFrom = 10;

  BridgedChat? get _chat => widget.repo.chat(widget.chatId);
  String get _network => widget.platform?.name ?? context.l10n.theNetwork;

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_changed);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.repo.removeListener(_changed);
    _find.dispose();
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  /// Whether the network has members that are not listed here and can look for them.
  bool _more(GroupDetails? g) => (g?.partial ?? false) && widget.api is ChatSearcher;

  void _findChanged(String _) {
    _findRun++;
    setState(() {
      _found = const [];
      _foundNext = _findError = '';
      _finding = _asked = false;
    });
  }

  Future<void> _findMembers() async {
    if (!_more(_group) || _finding || _find.text.trim().isEmpty) return;
    final run = _findRun;
    setState(() {
      _finding = _asked = true;
      _findError = '';
    });
    try {
      final page = await (widget.api as ChatSearcher).searchMembers(widget.chatId, _find.text.trim(), cursor: _foundNext);
      if (!mounted || run != _findRun) return;
      setState(() {
        _found = [..._found, ...page.members];
        _foundNext = page.next;
      });
    } on GatewayException catch (e) {
      if (mounted && run == _findRun) setState(() => _findError = e.message);
    } finally {
      if (mounted && run == _findRun) setState(() => _finding = false);
    }
  }

  /// The members to list: all that are here, or those the search is for.
  List<GroupMember> _members(GroupDetails g) {
    final q = _find.text.trim();
    if (q.isEmpty) return g.members;
    final here = [for (final m in g.members) if (ReadCache.holdsWords(m.name, q)) m];
    final ids = {for (final m in here) m.id};
    return [...here, for (final m in _found) if (ids.add(m.id)) m];
  }

  Future<void> _loadProfile() async {
    try {
      final p = await widget.api.profile(widget.chatId);
      if (mounted) setState(() => _profile = p);
    } on GatewayException {
      // The page shows what the group call knows; if neither answers, _load says why.
    }
  }

  /// The page is drawn from the member call, or, when the network keeps that from this person (a channel lists its
  /// members to its admins only), from the profile alone: what the person may not do is simply not on the page.
  GroupDetails? get _shown {
    final g = _group;
    if (g != null) return g;
    final p = _profile;
    if (p == null) return null;
    return GroupDetails(chatId: widget.chatId, name: p.name.isEmpty ? (_chat?.title ?? '') : p.name, topic: p.about, avatar: p.avatar);
  }

  Future<void> _load() async {
    final profile = _loadProfile();
    try {
      final g = await widget.api.group(widget.chatId);
      if (mounted) {
        setState(() {
          _group = g;
          _error = '';
        });
      }
    } on GatewayException catch (e) {
      await profile;
      if (mounted && _group == null) setState(() => _error = _profile == null ? e.message : '');
    }
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  /// Runs a change, then says what the network answered and reads the group again.
  Future<bool> _do(Future<GroupOutcome> Function() change, {String done = ''}) async {
    if (_busy) return false;
    setState(() => _busy = true);
    var ok = false;
    try {
      final o = await change();
      ok = o.ok;
      if (o.pending) {
        _snack(context.l10n.sentHasNotConfirmedItYet(_network));
      } else if (done.isNotEmpty) {
        _snack(done);
      }
    } on GatewayException catch (e) {
      _snack(e.message);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    // The bridge puts the room right again if it refused; the page shows how it really is.
    unawaited(widget.repo.refreshChats());
    await _load();
    return ok;
  }

  Future<void> _edit(GroupDetails g) async {
    final r = await showAppForm<_Edit>(context, _EditForm(group: g, pick: widget.pickPicture ?? pickGroupPicture));
    if (r == null || !mounted) return;
    var mxc = '';
    if (r.picture != null) {
      try {
        mxc = await widget.api.uploadAvatar(r.picture!.bytes, r.picture!.mime);
      } on GatewayException catch (e) {
        _snack(e.message);
        return;
      }
    }
    await _do(() => widget.api.editGroup(widget.chatId, name: r.name, topic: r.topic, avatarMxc: mxc), done: context.l10n.saved);
  }

  Future<void> _add(GroupDetails g) async {
    final platform = widget.platform;
    final chat = _chat;
    if (platform == null || chat == null) return;
    final picked = await showPeoplePicker(context,
        api: widget.api, platform: platform, login: chat.loginId, exclude: {for (final m in g.members) m.id}, title: context.l10n.addPeople, action: context.l10n.add2, needMxid: true);
    if (picked == null || picked.isEmpty || !mounted) return;
    var added = 0;
    for (final p in picked) {
      if (!await _do(() => widget.api.addMember(widget.chatId, p.mxid))) break;
      added++;
    }
    if (added > 0) _snack(added == 1 ? context.l10n.added(picked.first.label) : context.l10n.addedPeople(added));
  }

  Future<void> _memberMenu(GroupDetails g, GroupMember m) async {
    final choice = await showAppSheet<String>(
      context,
      SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.md, AppSpacing.xs, AppSpacing.md, AppSpacing.xs), child: Align(alignment: AlignmentDirectional.centerStart, child: Text(m.name, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)))),
          if (m.canSetRole)
            ListTile(
              key: const ValueKey('member-role'),
              leading: Icon(m.admin ? Icons.remove_moderator_outlined : Icons.admin_panel_settings_outlined),
              title: Text(m.admin ? context.l10n.removeAsAdmin : context.l10n.makeAdmin),
              onTap: () => Navigator.pop(context, 'role'),
            ),
          if (m.canRemove)
            ListTile(
              key: const ValueKey('member-remove'),
              leading: Icon(Icons.person_remove_outlined, color: Theme.of(context).colorScheme.error),
              title: Text(m.pending ? context.l10n.cancelInvitation : context.l10n.removeFromGroup, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              onTap: () => Navigator.pop(context, 'remove'),
            ),
        ]),
      ),
    );
    if (choice == null || !mounted) return;
    if (choice == 'role') {
      await _do(() => widget.api.setRole(widget.chatId, m.id, admin: !m.admin), done: m.admin ? context.l10n.isNoLongerAnAdmin(m.name) : context.l10n.isAnAdminNow(m.name));
    } else if (choice == 'remove') {
      final ok = await confirmAppAction(context,
          icon: Icons.person_remove_outlined, title: context.l10n.remove3(m.name), message: context.l10n.theyWillBeTakenOutOf(_network), action: context.l10n.remove, destructive: false);
      if (ok && mounted) await _do(() => widget.api.removeMember(widget.chatId, m.id), done: context.l10n.wasRemoved(m.name));
    }
  }

  Future<void> _leave(GroupDetails g) async {
    final ok = await confirmAppAction(context,
        icon: Icons.logout_rounded, title: context.l10n.leave2(g.name), message: context.l10n.youWillLeaveTheGroupOn(_network), action: context.l10n.leave, destructive: false);
    if (!ok || !mounted) return;
    setState(() => _busy = true);
    try {
      final o = await widget.repo.leaveGroup(widget.chatId);
      if (!mounted) return;
      if (o.pending) {
        _snack(context.l10n.sentHasNotConfirmedThatYou(_network));
        setState(() => _busy = false);
        return;
      }
      // $_network is told by its bridge; it does not report back to a group the person has left.
      _snack(context.l10n.youLeft(g.name));
      Navigator.of(context).pop(leftGroup);
    } on GatewayException catch (e) {
      _snack(e.message);
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final g = _shown;
    final chat = _chat;
    return Scaffold(
      appBar: PageAppBar(title: Text(context.l10n.groupInfo)),
      body: SafeArea(
        child: g == null
            ? Center(
                child: _error.isEmpty
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(_error, textAlign: TextAlign.center),
                        TextButton(onPressed: _load, child: Text(context.l10n.tryAgain)),
                      ]),
              )
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(padding: const EdgeInsets.only(bottom: AppSpacing.xl), children: [
                  _header(context, g, chat),
                  if (_searchable(g)) _memberSearch(context),
                  for (final m in _members(g)) _memberTile(context, g, m),
                  ..._membersFoot(context, g),
                  if (g.can.leave) ...[
                    const Divider(),
                    ListTile(
                      key: const ValueKey('leave-group'),
                      leading: Icon(Icons.logout_rounded, color: Theme.of(context).colorScheme.error),
                      title: Text(context.l10n.leaveGroup, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                      onTap: _busy ? null : () => _leave(g),
                    ),
                  ],
                ]),
              ),
      ),
    );
  }

  bool _searchable(GroupDetails g) => g.members.length > _searchFrom || _more(g);

  Widget _memberSearch(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.md, 0, AppSpacing.md, AppSpacing.xs),
        child: SoftSearchField(
          key: const ValueKey('member-search'),
          controller: _find,
          dense: true,
          textInputAction: TextInputAction.search,
          hintText: exploreText(context, 'Search members', 'جستجوی اعضا'),
          onChanged: _findChanged,
          onSubmitted: (_) => unawaited(_findMembers()),
        ),
      );

  /// What stands under the members: more of them, that a search is running, or that not all are listed.
  List<Widget> _membersFoot(BuildContext context, GroupDetails g) {
    final searching = _find.text.trim().isNotEmpty;
    final String note;
    if (_findError.isNotEmpty) {
      note = _findError;
    } else if (searching) {
      note = _finding || _members(g).isNotEmpty || _more(g) && !_asked ? '' : exploreText(context, 'No member with that name.', 'عضوی با این نام نیست.');
    } else {
      note = g.partial ? exploreText(context, 'Only ${g.members.length} members are listed here. Search to find the others.', 'اینجا فقط ${g.members.length} عضو دیده می‌شود. برای یافتن بقیه جستجو کنید.') : '';
    }
    return [
      if (_finding) const Padding(padding: EdgeInsets.all(AppSpacing.md), child: Center(child: SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)))),
      if (note.isNotEmpty)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.sm, AppSpacing.lg, AppSpacing.sm),
          child: Text(note, key: const ValueKey('members-note'), textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, fontSize: 12.5)),
        ),
      if (!_finding && searching && _more(g) && (!_asked || _foundNext.isNotEmpty || _findError.isNotEmpty))
        Center(
          child: TextButton(
            key: const ValueKey('members-more'),
            onPressed: () => unawaited(_findMembers()),
            child: Text(!_asked
                ? exploreText(context, 'Search all members', 'جستجو در همه‌ی اعضا')
                : _findError.isNotEmpty
                    ? context.l10n.tryAgain
                    : exploreText(context, 'Show more', 'بیشتر')),
          ),
        ),
    ];
  }

  Widget _header(BuildContext context, GroupDetails g, BridgedChat? chat) {
    final scheme = Theme.of(context).colorScheme;
    final p = _profile;
    final joined = g.members.where((m) => !m.pending).length;
    final count = p != null && p.members > 0 ? p.members : joined;
    final channel = (p?.rich ?? false) && p!.isChannel;
    final noun = channel ? exploreText(context, count == 1 ? 'subscriber' : 'subscribers', 'مشترک') : exploreText(context, count == 1 ? 'member' : 'members', 'عضو');
    final online = p != null && p.online > 0 ? exploreText(context, ', ${p.online} online', '، ${p.online} آنلاین') : '';
    final url = widget.api.mediaUrlNow(p?.avatar.isNotEmpty == true ? p!.avatar : g.avatar) ?? widget.api.mediaUrlNow(chat?.avatar ?? '');
    final rich = p?.rich ?? false;
    return Column(children: [
      ProfileHero(
        avatar: ProfileAvatar(name: g.name, id: widget.chatId, url: url, radius: 58),
        name: g.name,
        nameKey: const ValueKey('group-title'),
        status: '$count $noun$online · $_network',
        verified: p?.verified ?? false,
        warning: p?.warning ?? '',
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 4),
        child: Row(children: [
          if (chat != null)
            ProfileAction(
              key: const ValueKey('profile-mute'),
              icon: chat.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined,
              label: chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat,
              onTap: () => unawaited(widget.repo.setChatPrefs(chat.id, muted: !chat.muted)),
            ),
          if (g.can.edit) ProfileAction(key: const ValueKey('edit-group'), icon: Icons.edit_rounded, label: context.l10n.edit, onTap: _busy ? null : () => _edit(g)),
          if (g.can.invite) ProfileAction(key: const ValueKey('add-members'), icon: Icons.person_add_alt_1_rounded, label: context.l10n.addPeople, onTap: _busy ? null : () => _add(g)),
        ]),
      ),
      if (g.topic.isNotEmpty && !rich)
        Padding(padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0), child: Text(g.topic, key: const ValueKey('group-topic-text'), textAlign: TextAlign.center)),
      if (rich) ProfileSection(children: profileInfoRows(context, p!, openUrl: (u) => unawaited(openProfileUrl(context, u)))),
      if (!rich && p != null)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
          child: Text(exploreText(context, '$_network shares only the name, picture and topic of a group here.', '$_network فقط نام، تصویر و موضوع گروه را می‌دهد.'),
              key: const ValueKey('profile-thin'), textAlign: TextAlign.center, style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5)),
        ),
      if (g.members.isNotEmpty)
      Padding(
        padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, AppSpacing.xs),
        child: Align(alignment: AlignmentDirectional.centerStart, child: Text(exploreText(context, 'Members', 'اعضا'), style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w700, fontSize: 13.5))),
      ),
    ]);
  }

  Widget _memberTile(BuildContext context, GroupDetails g, GroupMember m) {
    final scheme = Theme.of(context).colorScheme;
    final url = m.avatar.isEmpty ? null : widget.api.mediaUrlNow(m.avatar);
    final actions = m.canRemove || m.canSetRole;
    return ListTile(
      key: ValueKey('member-${m.id}'),
      leading: AppAvatar(m.name.isEmpty ? '?' : String.fromCharCode(m.name.runes.first).toUpperCase(), color: senderColor(scheme, m.id), radius: 20, image: url == null ? null : cachedNetworkImage(url, cacheWidth: 160)),
      title: Text(m.me ? '${m.name} (you)' : m.name, maxLines: 1, overflow: TextOverflow.ellipsis),
      subtitle: m.pending ? Text(context.l10n.invited) : null,
      trailing: (m.admin || actions)
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              if (m.admin)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(color: scheme.primaryContainer, borderRadius: BorderRadius.circular(999)),
                  child: Text(context.l10n.admin, style: TextStyle(color: scheme.onPrimaryContainer, fontSize: 11.5, fontWeight: FontWeight.w700)),
                ),
              if (actions) IconButton(key: ValueKey('member-menu-${m.id}'), tooltip: context.l10n.more, icon: const Icon(Icons.more_vert_rounded), onPressed: _busy ? null : () => _memberMenu(g, m)),
            ])
          : null,
      onTap: m.me ? null : () => unawaited(openChatProfile(context, repo: widget.repo, api: widget.api, chatId: widget.chatId, userId: m.id, onMessage: widget.onMessage)),
      onLongPress: actions && !_busy ? () => _memberMenu(g, m) : null,
    );
  }
}

class _Edit {
  const _Edit({this.name, this.topic, this.picture});
  final String? name;
  final String? topic;
  final PickedAttachment? picture;
}

/// Edits what the person may edit: a field they may not change is not on the form.
class _EditForm extends StatefulWidget {
  const _EditForm({required this.group, required this.pick});
  final GroupDetails group;
  final AvatarPicker pick;
  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late final _name = TextEditingController(text: widget.group.name);
  late final _topic = TextEditingController(text: widget.group.topic);
  PickedAttachment? _picture;

  @override
  void initState() {
    super.initState();
    _name.addListener(() => setState(() {}));
    _topic.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _name.dispose();
    _topic.dispose();
    super.dispose();
  }

  bool get _nameChanged => widget.group.can.rename && _name.text.trim() != widget.group.name;
  bool get _topicChanged => widget.group.can.topic && _topic.text.trim() != widget.group.topic;
  bool get _valid => (!widget.group.can.rename || _name.text.trim().isNotEmpty) && (_nameChanged || _topicChanged || _picture != null);

  @override
  Widget build(BuildContext context) {
    final can = widget.group.can;
    return AppFormFrame(
      icon: Icons.edit_rounded,
      title: context.l10n.editGroup,
      submit: context.l10n.save,
      onSubmit: _valid
          ? () => Navigator.pop(context, _Edit(name: _nameChanged ? _name.text.trim() : null, topic: _topicChanged ? _topic.text.trim() : null, picture: _picture))
          : null,
      children: [
        if (can.avatar)
          Row(children: [
            InkWell(
              key: const ValueKey('edit-picture'),
              customBorder: const CircleBorder(),
              onTap: () async {
                final f = await widget.pick();
                if (f != null && mounted) setState(() => _picture = f);
              },
              child: CircleAvatar(radius: 30, foregroundImage: _picture == null ? null : MemoryImage(_picture!.bytes), onForegroundImageError: _picture == null ? null : (_, __) {}, child: const Icon(Icons.add_a_photo_rounded)),
            ),
            const SizedBox(width: AppSpacing.sm),
            Text(_picture == null ? context.l10n.changePicture : context.l10n.newPictureChosen),
          ]),
        if (can.rename) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppFieldLabel(context.l10n.name), TextField(key: const ValueKey('edit-name'), controller: _name, textCapitalization: TextCapitalization.sentences)]),
        if (can.topic) Column(crossAxisAlignment: CrossAxisAlignment.start, children: [AppFieldLabel(context.l10n.topic), TextField(key: const ValueKey('edit-topic'), controller: _topic, minLines: 1, maxLines: 4)]),
      ],
    );
  }
}
