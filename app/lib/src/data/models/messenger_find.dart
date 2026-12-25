/// What the node's `messenger.find` speaks: searching a messenger for people, channels, posts, media and the rest,
/// in one shape for every network.
library;

import 'messenger.dart';

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _str(Object? v) => v is String ? v : (v == null ? '' : '$v');
List<String> _strings(Object? v) => [for (final e in (v is List ? v : const [])) '$e'];

/// The kinds of thing a messenger can be searched for.
abstract final class FindKinds {
  static const people = 'people', channels = 'channels', groups = 'groups', servers = 'servers', bots = 'bots', apps = 'apps';
  static const feeds = 'feeds', packs = 'packs', posts = 'posts', messages = 'messages', media = 'media';
}

/// One kind of thing a network can be searched for (`finds` of `messenger.platforms`).
class FindOffer {
  const FindOffer({required this.kind, this.scope = 'public', this.discover = false, this.public = false, this.quota = false, this.careful = '', this.media = const [], this.sorts = const []});
  final String kind;

  /// `public`: the network's public directory or posts. `mine`: the person's own chats, contacts or workspace.
  final String scope;

  /// An empty query answers with what is popular or recommended.
  final bool discover;

  /// Works with no account of the person on the network.
  final bool public;

  /// A search uses up an allowance, so it only runs when the person asks for it.
  final bool quota;

  /// Why it stays off until the person turns it on (`account_risk`); empty for the rest.
  final String careful;

  /// What a media search can be narrowed to, and the orders a search takes.
  final List<String> media, sorts;

  bool get risky => careful.isNotEmpty;

  factory FindOffer.fromJson(Map<String, dynamic> j) => FindOffer(
        kind: _str(j['kind']),
        scope: _str(j['scope']),
        discover: j['discover'] == true,
        public: j['public'] == true,
        quota: j['quota'] == true,
        careful: _str(j['careful']),
        media: _strings(j['media']),
        sorts: _strings(j['sorts']),
      );
}

/// One search answer.
class Found {
  const Found({
    required this.kind,
    required this.id,
    required this.title,
    this.handle = '',
    this.text = '',
    this.avatar = '',
    this.members = 0,
    this.online = 0,
    this.verified = false,
    this.warning = '',
    this.joined = false,
    this.chatId = '',
    this.open = '',
    this.url = '',
    this.message,
    this.where = '',
    this.views = 0,
    this.likes = 0,
    this.reposts = 0,
    this.replies = 0,
    this.ad = '',
    this.adInfo = '',
  });
  final String kind;

  /// The network's id of it, handed back to look at it, join it or open it. [handle] finds it again when the id no longer does.
  final String id, handle;
  final String title, text, avatar;
  final int members, online;
  final bool verified;

  /// scam, fake or sensitive; empty for the rest.
  final String warning;
  final bool joined;
  final String chatId;

  /// What a tap does: `chat`, `start` (a chat with it), `peek` (look before joining), `app` or `link`.
  final String open;
  final String url;

  /// The post or message found, and the name of the chat it is in.
  final BridgedMessage? message;
  final String where;
  final int views, likes, reposts, replies;

  /// Set on an answer the network was paid to show: handed back when it was seen or tapped.
  final String ad, adInfo;

  bool get sponsored => ad.isNotEmpty;
  bool get sensitive => warning == 'sensitive';

  /// Someone the network itself says to stay away from.
  bool get suspicious => warning == 'scam' || warning == 'fake';

  factory Found.fromJson(Map<String, dynamic> j) => Found(
        kind: _str(j['kind']),
        id: _str(j['id']),
        handle: _str(j['handle']),
        title: _str(j['title']),
        text: _str(j['text']),
        avatar: _str(j['avatar']),
        members: _int(j['members']),
        online: _int(j['online']),
        verified: j['verified'] == true,
        warning: _str(j['warning']),
        joined: j['joined'] == true,
        chatId: _str(j['chat_id']),
        open: _str(j['open']),
        url: _str(j['url']),
        message: j['message'] is Map ? BridgedMessage.fromJson((j['message'] as Map).cast()) : null,
        where: _str(j['where']),
        views: _int(j['views']),
        likes: _int(j['likes']),
        reposts: _int(j['reposts']),
        replies: _int(j['replies']),
        ad: _str(j['ad']),
        adInfo: _str(j['ad_info']),
      );
}

/// What is left of a network's search allowance.
class FindQuota {
  const FindQuota({this.total = 0, this.left = 0, this.resetAt = 0, this.stars = 0, this.free = false, this.premium = false});
  final int total, left;

  /// When it is whole again (ms); 0 when the network did not say.
  final int resetAt;

  /// The price of one search after the allowance, in Telegram Stars.
  final int stars;

  /// This very query costs nothing.
  final bool free;

  /// The network answers this search only to paying accounts.
  final bool premium;

  factory FindQuota.fromJson(Map<String, dynamic> j) =>
      FindQuota(total: _int(j['total']), left: _int(j['left']), resetAt: _int(j['reset_at']), stars: _int(j['stars']), free: j['free'] == true, premium: j['premium'] == true);
}

/// A page of answers.
class FindPage {
  const FindPage({this.hits = const [], this.next = '', this.quota, this.waitUntil = 0});
  final List<Found> hits;
  final String next;
  final FindQuota? quota;

  /// The network asked to slow down until then (ms); 0 when it did not.
  final int waitUntil;

  factory FindPage.fromJson(Map<String, dynamic> j) => FindPage(
        hits: [for (final h in (j['hits'] as List? ?? const [])) if (h is Map) Found.fromJson(h.cast())],
        next: _str(j['next']),
        quota: j['quota'] is Map ? FindQuota.fromJson((j['quota'] as Map).cast()) : null,
        waitUntil: _int(j['wait_until']),
      );
}

/// A public chat looked at before joining it.
class FoundPeek {
  const FoundPeek({required this.chat, this.profile, this.joined = false, this.canJoin = false, this.canRead = false});
  final BridgedChat chat;
  final BridgedProfile? profile;
  final bool joined, canJoin, canRead;
}

/// A message this device keeps, found without asking anyone.
class KeptMessage {
  const KeptMessage(this.chatId, this.message);
  final String chatId;
  final BridgedMessage message;
}
