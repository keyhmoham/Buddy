import 'messenger.dart';
import 'messenger_find.dart';
import 'messenger_json.dart';
import 'profile_link.dart';

export 'profile_link.dart';

/// Which changes to a group a network's bridge takes from this app.
class GroupSupport {
  const GroupSupport({
    this.rename = false,
    this.topic = false,
    this.avatar = false,
    this.invite = false,
    this.kick = false,
    this.leave = false,
    this.roles = false,
  });
  final bool rename, topic, avatar, invite, kick, leave, roles;

  bool get any => rename || topic || avatar || invite || kick || leave || roles;

  factory GroupSupport.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return GroupSupport(
      rename: messengerBool(j['rename']),
      topic: messengerBool(j['topic']),
      avatar: messengerBool(j['avatar']),
      invite: messengerBool(j['invite']),
      kick: messengerBool(j['kick']),
      leave: messengerBool(j['leave']),
      roles: messengerBool(j['roles']),
    );
  }
}

/// How a bridge limits one field of a new group.
class GroupFieldRule {
  const GroupFieldRule({
    this.allowed = false,
    this.required = false,
    this.minLength = 0,
    this.maxLength = 0,
    this.timers = const [],
  });
  final bool allowed;
  final bool required;
  final int minLength;
  final int maxLength;

  /// For disappearing messages: the timers the network allows, in milliseconds.
  final List<int> timers;

  factory GroupFieldRule.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    final settings = j['settings'] is Map ? (j['settings'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return GroupFieldRule(
      allowed: messengerBool(j['allowed']),
      required: messengerBool(j['required']),
      minLength: messengerInt(j['min_length']),
      maxLength: messengerInt(j['max_length']),
      timers: [for (final t in (settings['timers'] as List? ?? const [])) messengerInt(t)],
    );
  }
}

/// One kind of group a network can create ("group", "public-channel"...), with the bridge's limits.
class GroupType {
  const GroupType({
    required this.id,
    this.description = '',
    this.name = const GroupFieldRule(),
    this.username = const GroupFieldRule(),
    this.avatar = const GroupFieldRule(),
    this.topic = const GroupFieldRule(),
    this.disappear = const GroupFieldRule(),
    this.participants = const GroupFieldRule(),
  });
  final String id;
  final String description;
  final GroupFieldRule name, username, avatar, topic, disappear, participants;

  factory GroupType.fromJson(Map<String, dynamic> j) => GroupType(
    id: messengerStr(j['id']),
    description: messengerStr(j['description']),
    name: GroupFieldRule.fromJson(j['name']),
    username: GroupFieldRule.fromJson(j['username']),
    avatar: GroupFieldRule.fromJson(j['avatar']),
    topic: GroupFieldRule.fromJson(j['topic']),
    disappear: GroupFieldRule.fromJson(j['disappear']),
    participants: GroupFieldRule.fromJson(j['participants']),
  );
}

/// What groups a network can create, and what it lets be changed afterwards.
class GroupTypes {
  const GroupTypes({this.types = const [], this.manage = const GroupSupport()});
  final List<GroupType> types;
  final GroupSupport manage;
  bool get canCreate => types.isNotEmpty;

  factory GroupTypes.fromJson(Map<String, dynamic> j) =>
      GroupTypes(types: messengerList(j['types'], GroupType.fromJson), manage: GroupSupport.fromJson(j['manage']));
}

/// A person of a network: someone to add to a group.
class PersonRef {
  const PersonRef({required this.id, this.name = '', this.avatar = '', this.mxid = '', this.identifiers = const []});
  final String id;
  final String name;
  final String avatar;

  /// The person's Matrix user (what the gateway invites to an existing group).
  final String mxid;
  final List<String> identifiers;

  String get label => name.isNotEmpty ? name : (identifiers.isNotEmpty ? identifiers.first : id);

  factory PersonRef.fromJson(Map<String, dynamic> j) => PersonRef(
    id: messengerStr(j['id']),
    name: messengerStr(j['name']),
    avatar: messengerStr(j['avatar']),
    mxid: messengerStr(j['mxid']),
    identifiers: [for (final i in (j['identifiers'] as List? ?? const [])) '$i'],
  );
}

/// One member of a group.
class GroupMember {
  const GroupMember({
    required this.id,
    required this.name,
    this.avatar = '',
    this.me = false,
    this.admin = false,
    this.pending = false,
    this.canRemove = false,
    this.canSetRole = false,
  });
  final String id;
  final String name;
  final String avatar;
  final bool me;
  final bool admin;

  /// Invited, not joined yet.
  final bool pending;
  final bool canRemove;
  final bool canSetRole;

  factory GroupMember.fromJson(Map<String, dynamic> j) => GroupMember(
    id: messengerStr(j['id']),
    name: messengerStr(j['name']),
    avatar: messengerStr(j['avatar']),
    me: messengerBool(j['me']),
    admin: messengerStr(j['role']) == 'admin',
    pending: messengerBool(j['pending']),
    canRemove: messengerBool(j['can_remove']),
    canSetRole: messengerBool(j['can_set_role']),
  );
}

/// What the person may do to a group right now: their power in the room, narrowed by what the
/// network's bridge takes.
class GroupCan {
  const GroupCan({
    this.rename = false,
    this.topic = false,
    this.avatar = false,
    this.invite = false,
    this.kick = false,
    this.roles = false,
    this.leave = false,
  });
  final bool rename, topic, avatar, invite, kick, roles, leave;

  bool get edit => rename || topic || avatar;

  factory GroupCan.fromJson(Object? v) {
    final j = v is Map ? v.cast<String, dynamic>() : const <String, dynamic>{};
    return GroupCan(
      rename: messengerBool(j['rename']),
      topic: messengerBool(j['topic']),
      avatar: messengerBool(j['avatar']),
      invite: messengerBool(j['invite']),
      kick: messengerBool(j['kick']),
      roles: messengerBool(j['roles']),
      leave: messengerBool(j['leave']),
    );
  }
}

/// Whether someone is around, as the network says it. Nothing is guessed: all empty means the network did not say.
class BridgedPresence {
  const BridgedPresence({this.online = false, this.lastSeen, this.approx = ''});
  final bool online;
  final DateTime? lastSeen;

  /// A coarse answer when the exact time is hidden: recently, last_week or last_month.
  final String approx;
  bool get known => online || lastSeen != null || approx.isNotEmpty;
  factory BridgedPresence.fromJson(Map<String, dynamic> j) {
    final ms = messengerInt(j['last_seen']);
    return BridgedPresence(
      online: messengerBool(j['online']),
      lastSeen: ms > 0 ? DateTime.fromMillisecondsSinceEpoch(ms) : null,
      approx: messengerStr(j['approx']),
    );
  }
}

/// One more labelled line a network gives (a title, pronouns, a role). [key] is stable ("title", "pronouns", ...).
class ProfileField {
  const ProfileField({required this.key, required this.label, required this.value});
  final String key;
  final String label;
  final String value;
}

/// The profile of a person, a group or a channel, in one shape for every network (the node's `messenger.profile`).
/// A field the network has no word for is empty; [rich] false means only what the chat list knew.
class BridgedProfile {
  const BridgedProfile({
    required this.chatId,
    this.platform = '',
    this.kind = 'dm',
    this.userId = '',
    this.name = '',
    this.username = '',
    this.about = '',
    this.avatar = '',
    this.phone = '',
    this.email = '',
    this.birthday = '',
    this.verified = false,
    this.bot = false,
    this.warning = '',
    this.contact = false,
    this.blocked = false,
    this.canMessage = false,
    this.messageTo = '',
    this.presence,
    this.members = 0,
    this.online = 0,
    this.admins = 0,
    this.banned = 0,
    this.commonChats = 0,
    this.created,
    this.isPublic = false,
    this.inviteLink = '',
    this.slowmodeSeconds = 0,
    this.disappearingSeconds = 0,
    this.linkedChat = '',
    this.links = const [],
    this.fields = const [],
    this.stories = const [],
    this.rich = false,
  });
  final String chatId;
  final String platform;

  /// dm (a person), group or channel.
  final String kind;

  /// Set when this is a participant seen in a chat, not the chat itself.
  final String userId;
  final String name;
  final String username;
  final String about;
  final String avatar;
  final String phone;
  final String email;
  final String birthday;
  final bool verified;
  final bool bot;

  /// The network's own flag on the account: scam, fake, restricted, deleted, deactivated, archived.
  final String warning;
  final bool contact;
  final bool blocked;

  /// What opens a direct chat with this person, as `messenger.chat_start` takes it; empty from a node that does not say.
  final String messageTo;

  /// The network opens a direct chat with this person from here.
  final bool canMessage;
  final BridgedPresence? presence;
  final int members;
  final int online;
  final int admins;
  final int banned;
  final int commonChats;
  final DateTime? created;
  final bool isPublic;
  final String inviteLink;
  final int slowmodeSeconds;
  final int disappearingSeconds;
  final String linkedChat;
  final List<ProfileLink> links;
  final List<ProfileField> fields;

  /// Stories to open: the one with an author was told in the last day, the others are kept.
  final List<Found> stories;
  final bool rich;

  bool get isPerson => kind == 'dm';
  bool get isChannel => kind == 'channel';
  factory BridgedProfile.fromJson(Map<String, dynamic> j) {
    final p = j['profile'] is Map ? (j['profile'] as Map).cast<String, dynamic>() : j;
    final created = messengerInt(p['created']);
    return BridgedProfile(
      chatId: messengerStr(p['chat_id']),
      platform: messengerStr(p['platform']),
      kind: messengerStr(p['kind']).isEmpty ? 'dm' : messengerStr(p['kind']),
      userId: messengerStr(p['user_id']),
      name: messengerStr(p['name']),
      username: messengerStr(p['username']),
      about: messengerStr(p['about']),
      avatar: messengerStr(p['avatar']),
      phone: messengerStr(p['phone']),
      email: messengerStr(p['email']),
      birthday: messengerStr(p['birthday']),
      verified: messengerBool(p['verified']),
      bot: messengerBool(p['bot']),
      warning: messengerStr(p['warning']),
      contact: messengerBool(p['contact']),
      blocked: messengerBool(p['blocked']),
      canMessage: messengerBool(p['can_message']),
      messageTo: messengerStr(p['message_to']),
      presence: p['presence'] is Map ? BridgedPresence.fromJson((p['presence'] as Map).cast<String, dynamic>()) : null,
      members: messengerInt(p['members']),
      online: messengerInt(p['online']),
      admins: messengerInt(p['admins']),
      banned: messengerInt(p['banned']),
      commonChats: messengerInt(p['common_chats']),
      created: created > 0 ? DateTime.fromMillisecondsSinceEpoch(created) : null,
      isPublic: messengerBool(p['public']),
      inviteLink: messengerStr(p['invite_link']),
      slowmodeSeconds: messengerInt(p['slowmode_s']),
      disappearingSeconds: messengerInt(p['disappearing_s']),
      linkedChat: messengerStr(p['linked_chat']),
      links: messengerList(
        p['links'],
        (m) => ProfileLink(label: messengerStr(m['label']), url: messengerStr(m['url'])),
      ),
      fields: messengerList(
        p['fields'],
        (m) =>
            ProfileField(key: messengerStr(m['key']), label: messengerStr(m['label']), value: messengerStr(m['value'])),
      ),
      stories: messengerList(p['stories'], Found.fromJson),
      rich: messengerBool(p['rich']),
    );
  }
}

/// A group's page: details, members and what the person may do.
class GroupDetails {
  const GroupDetails({
    required this.chatId,
    required this.name,
    this.topic = '',
    this.avatar = '',
    this.members = const [],
    this.partial = false,
    this.can = const GroupCan(),
  });
  final String chatId;
  final String name;
  final String topic;
  final String avatar;
  final List<GroupMember> members;

  /// The network gave only some of the members: the rest are found by searching.
  final bool partial;
  final GroupCan can;

  factory GroupDetails.fromJson(Map<String, dynamic> j) {
    final g = j['group'] is Map ? (j['group'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return GroupDetails(
      chatId: messengerStr(g['chat_id']),
      name: messengerStr(g['name']),
      topic: messengerStr(g['topic']),
      avatar: messengerStr(g['avatar']),
      members: messengerList(g['members'], GroupMember.fromJson),
      partial: messengerBool(g['partial']),
      can: GroupCan.fromJson(j['can']),
    );
  }
}

/// What became of a change after the network's bridge handled it. [pending]: it was sent and
/// the network had not said yet.
class GroupOutcome {
  const GroupOutcome({this.ok = false, this.pending = false, this.unconfirmed = false});
  final bool ok;
  final bool pending;

  /// Done on this server; the network's own answer cannot be seen (leaving a group).
  final bool unconfirmed;
  factory GroupOutcome.fromJson(Map<String, dynamic> j) => GroupOutcome(
    ok: messengerBool(j['ok']),
    pending: messengerBool(j['pending']),
    unconfirmed: messengerBool(j['unconfirmed']),
  );
}

/// A group that was created. [failed] says who the network would not add, with why.
class NewGroup {
  const NewGroup({required this.chatId, this.pending = false, this.failed = const {}});
  final String chatId;
  final bool pending;
  final Map<String, String> failed;

  factory NewGroup.fromJson(Map<String, dynamic> j) {
    final f = j['failed'] is Map ? (j['failed'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return NewGroup(
      chatId: messengerStr(j['chat_id']),
      pending: messengerBool(j['pending']),
      failed: {
        for (final e in f.entries)
          e.key: e.value is Map ? messengerStr((e.value as Map)['reason']) : messengerStr(e.value),
      },
    );
  }
}

/// A public chat looked at before joining it.
class FoundPeek {
  const FoundPeek({required this.chat, this.profile, this.joined = false, this.canJoin = false, this.canRead = false});
  final BridgedChat chat;
  final BridgedProfile? profile;
  final bool joined, canJoin, canRead;
}

/// Members of a group whose names hold some words.
class MemberPage {
  const MemberPage({this.members = const [], this.next = ''});
  final List<GroupMember> members;
  final String next;

  factory MemberPage.fromJson(Map<String, dynamic> j) =>
      MemberPage(members: messengerList(j['members'], GroupMember.fromJson), next: messengerStr(j['next']));
}
