import 'dart:async';

import 'package:flutter/widgets.dart';

import '../../../../core/cache/read_cache.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_group.dart';
import '../chat/attachments.dart';
import 'chat_profile_model.dart';

/// A group or channel of a messenger: what it is, who is in it, and what the
/// person may do about it.
///
/// What they may change is their power in the room and what the network's
/// bridge takes from this app; the gateway works that out ([GroupDetails.can]).
class GroupProfileModel extends ChatProfileModel {
  GroupProfileModel({
    required super.repo,
    required super.api,
    required super.chatId,
  });

  GroupDetails? _group;

  /// The page is drawn from the member call, or, when the network keeps that
  /// from this person (a channel lists its members to its admins only), from
  /// the profile alone.
  GroupDetails? get group {
    final p = profile;
    if (_group != null || p == null) return _group;
    return GroupDetails(
      chatId: chatId,
      name: p.name.isEmpty ? (chat?.title ?? '') : p.name,
      topic: p.about,
      avatar: p.avatar,
    );
  }

  @override
  bool get ready => group != null;

  @override
  Future<void> read() async {
    final said = readAlso(() async => profile = await api.profile(chatId));
    try {
      _group = await api.group(chatId);
    } on GatewayException {
      await said;
      if (!ready) rethrow;
    }
  }

  // ── changes ──────────────────────────────────────────────────────────────

  /// Runs [change] on the network, then reads the group again: the bridge puts
  /// the room right when it refused, and the page shows how it really is.
  Future<GroupOutcome> apply(Future<GroupOutcome> Function() change) async {
    try {
      return await change();
    } finally {
      unawaited(repo.refreshChats());
      await load();
    }
  }

  /// Changes only what is given.
  Future<GroupOutcome> edit({
    String? name,
    String? topic,
    PickedAttachment? picture,
  }) async {
    final avatar = picture == null
        ? ''
        : await api.uploadAvatar(picture.bytes, picture.mime);
    return apply(
      () => api.editGroup(chatId, name: name, topic: topic, avatarMxc: avatar),
    );
  }

  /// Adds [people] one by one until the network does not take one. How many it
  /// took, and whether it still has to confirm the last.
  Future<({int added, bool pending})> add(List<PersonRef> people) async {
    var added = 0;
    for (final p in people) {
      final outcome = await apply(() => api.addMember(chatId, p.mxid));
      if (!outcome.ok) return (added: added, pending: outcome.pending);
      added++;
    }
    return (added: added, pending: false);
  }

  Future<GroupOutcome> setAdmin(GroupMember m, bool admin) =>
      apply(() => api.setRole(chatId, m.id, admin: admin));

  Future<GroupOutcome> remove(GroupMember m) =>
      apply(() => api.removeMember(chatId, m.id));

  Future<GroupOutcome> leave() => repo.leaveGroup(chatId);

  // ── finding a member ─────────────────────────────────────────────────────

  /// A group small enough to see at a glance needs no search.
  static const _searchFrom = 10;

  /// The names listed here as the person types, and all of the group's on the
  /// network when they press search.
  final search = TextEditingController();
  List<GroupMember> _found = const [];
  String _next = '';
  int _run = 0;

  /// The network is being asked; it was asked; why it did not answer.
  bool finding = false, asked = false;
  String findError = '';

  /// The network has members that are not listed here and can look for them.
  bool get canAsk => (_group?.partial ?? false) && api is ChatSearcher;
  bool get searchable => (_group?.members.length ?? 0) > _searchFrom || canAsk;
  bool get hasMore => _next.isNotEmpty;

  /// The members to list: all that are here, or those the search is for.
  List<GroupMember> get members {
    final all = group?.members ?? const <GroupMember>[];
    final q = search.text.trim();
    if (q.isEmpty) return all;
    final here = [
      for (final m in all)
        if (ReadCache.holdsWords(m.name, q)) m,
    ];
    final ids = {for (final m in here) m.id};
    return [
      ...here,
      for (final m in _found)
        if (ids.add(m.id)) m,
    ];
  }

  void searchChanged() {
    _run++;
    _found = const [];
    _next = findError = '';
    finding = asked = false;
    notifyListeners();
  }

  Future<void> ask() async {
    if (!canAsk || finding || search.text.trim().isEmpty) return;
    final run = _run;
    finding = asked = true;
    findError = '';
    notifyListeners();
    try {
      final page = await (api as ChatSearcher).searchMembers(
        chatId,
        search.text.trim(),
        cursor: _next,
      );
      if (run != _run) return;
      _found = [..._found, ...page.members];
      _next = page.next;
    } on GatewayException catch (e) {
      if (run == _run) findError = e.message;
    } finally {
      if (run == _run) finding = false;
      notifyListeners();
    }
  }

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }
}
