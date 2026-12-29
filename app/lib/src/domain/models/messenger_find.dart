/// What the node's `messenger.find` speaks: searching a messenger for people, channels, posts, media and the rest,
/// in one shape for every network.
library;

import 'messenger.dart';
import 'messenger_group.dart';
import 'messenger_message.dart';

int _int(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;
String _str(Object? v) => v is String ? v : (v == null ? '' : '$v');
List<String> _strings(Object? v) => [for (final e in (v is List ? v : const [])) '$e'];

List<Map<String, dynamic>> _maps(Object? v) => [
  for (final e in (v is List ? v : const []))
    if (e is Map) e.cast(),
];
List<BridgedMedia> _medias(Object? v) => [for (final m in _maps(v)) BridgedMedia.fromJson(m)];

/// The kinds of thing a messenger can be searched for.
abstract final class FindKinds {
  static const people = 'people',
      channels = 'channels',
      groups = 'groups',
      servers = 'servers',
      bots = 'bots',
      apps = 'apps';
  static const feeds = 'feeds', packs = 'packs', posts = 'posts', messages = 'messages', media = 'media';

  /// Only met on a page, never searched for.
  static const lists = 'lists', tag = 'tag';

  /// The servers the person is in.
  static const joined = 'joined';

  /// Whose stories there are, and the answers to a post, on networks that call them so.
  static const stories = 'stories', comments = 'comments';
}

/// What a network has to read besides chats (`places` of `messenger.platforms`), each a list of its own.
abstract final class Places {
  static const feed = 'feed', stories = 'stories', explore = 'explore', reels = 'reels', me = 'me';

  /// What `messenger.page` calls it.
  static String target(String place) => 'place:$place';
}

/// What a person can do with something found ([Found.can]).
abstract final class FoundActs {
  static const like = 'like', repost = 'repost', follow = 'follow', delete = 'delete', reply = 'reply', quote = 'quote';
  static const save = 'save';

  /// Only in [Found.did], beside [follow]: a private account has not answered yet.
  static const requested = 'requested';
}

/// One kind of thing a network can be searched for (`finds` of `messenger.platforms`).
class FindOffer {
  const FindOffer({
    required this.kind,
    this.scope = 'public',
    this.discover = false,
    this.public = false,
    this.quota = false,
    this.careful = '',
    this.recent = false,
    this.media = const [],
    this.sorts = const [],
  });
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

  /// Looks only at the recent messages of the chats: the network has no search, and the rest is found by searching in a chat.
  final bool recent;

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
    recent: j['recent'] == true,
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
    this.private = false,
    this.fresh = false,
    this.at = 0,
    this.chatId = '',
    this.open = '',
    this.url = '',
    this.message,
    this.where = '',
    this.views = 0,
    this.likes = 0,
    this.reposts = 0,
    this.replies = 0,
    this.album = const [],
    this.card,
    this.quote,
    this.author = '',
    this.by = '',
    this.pinned = false,
    this.depth = 0,
    this.page,
    this.can = const [],
    this.did = const [],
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

  /// Only the people they let in see what they post, so following them is a request.
  final bool private;

  /// It holds something the person has not seen yet (stories).
  final bool fresh;

  /// When the newest thing in it was told (ms); 0 when that means nothing.
  final int at;
  final String chatId;

  /// What a tap does: `chat`, `start` (a chat with it), `peek` (look before joining), `app`, `page` (Buddy draws it: [page] when it
  /// came along, else asked for by [id]) or `link`. Empty with a [message]: the message is all there is to see.
  final String open;
  final String url;

  /// The post or message found, and the name of the chat it is in.
  final BridgedMessage? message;
  final String where;
  final int views, likes, reposts, replies;

  /// Every picture or video of a post that has more than one, the web page it points to, and the post, feed or list it shows
  /// inside itself. A video's [card] has only its still.
  final List<BridgedMedia> album;
  final FoundCard? card;
  final Found? quote;

  /// The page of who wrote it, who brought it to the list it is in (a repost), whether its author keeps it on top, and how deep
  /// below its thread's post a reply is.
  final String author, by;
  final bool pinned;
  final int depth;
  final FoundPage? page;

  /// What the person may do with it, and which of like, repost, save and follow they already did ([FoundActs]).
  final List<String> can, did;

  /// Set on an answer the network was paid to show: handed back when it was seen or tapped.
  final String ad, adInfo;

  /// The same post [deep] levels below the post of its thread.
  Found under(int deep) => Found(
    kind: kind,
    id: id,
    title: title,
    handle: handle,
    text: text,
    avatar: avatar,
    verified: verified,
    warning: warning,
    open: open,
    url: url,
    message: message,
    where: where,
    likes: likes,
    reposts: reposts,
    replies: replies,
    album: album,
    card: card,
    quote: quote,
    author: author,
    can: can,
    did: did,
    depth: deep,
  );

  /// Every picture and video of a post, the first one first.
  List<BridgedMedia> get medias => album.isNotEmpty ? album : [?message?.media];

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
    private: j['private'] == true,
    fresh: j['new'] == true,
    at: _int(j['at']),
    chatId: _str(j['chat_id']),
    open: _str(j['open']),
    url: _str(j['url']),
    message: j['message'] is Map ? BridgedMessage.fromJson((j['message'] as Map).cast()) : null,
    where: _str(j['where']),
    views: _int(j['views']),
    likes: _int(j['likes']),
    reposts: _int(j['reposts']),
    replies: _int(j['replies']),
    album: _medias(j['album']),
    card: j['card'] is Map ? FoundCard.fromJson((j['card'] as Map).cast()) : null,
    quote: j['quote'] is Map ? Found.fromJson((j['quote'] as Map).cast()) : null,
    author: _str(j['author']),
    by: _str(j['by']),
    pinned: j['pinned'] == true,
    depth: _int(j['depth']),
    page: j['page'] is Map ? FoundPage.fromJson((j['page'] as Map).cast()) : null,
    can: _strings(j['can']),
    did: _strings(j['did']),
    ad: _str(j['ad']),
    adInfo: _str(j['ad_info']),
  );
}

/// A web page a post points to.
class FoundCard {
  const FoundCard({this.url = '', this.title = '', this.text = '', this.picture = ''});
  final String url, title, text, picture;
  factory FoundCard.fromJson(Map<String, dynamic> j) =>
      FoundCard(url: _str(j['url']), title: _str(j['title']), text: _str(j['text']), picture: _str(j['picture']));
}

/// What a network shows of a person, a post with its answers, a feed, a list, a server or an app, for Buddy to draw itself
/// (`messenger.page`). A field with nothing in it was not told.
class FoundPage {
  const FoundPage({
    this.about,
    this.banner = '',
    this.facts = const [],
    this.tags = const [],
    this.pictures = const [],
    this.stories = const [],
    this.commands = const [],
    this.links = const [],
    this.tabs = const [],
    this.tab = '',
    this.above = const [],
    this.hits = const [],
    this.next = '',
    this.message = '',
    this.act = '',
    this.actUrl = '',
    this.note = '',
  });

  /// What the page is of; for a thread, the post. Null when the answer that carries the page says it all.
  final Found? about;
  final String banner;

  /// Counts and dates (ms) by key: followers, following, posts, likes, members, online, servers, used, joined.
  final List<(String, int)> facts;
  final List<String> tags;
  final List<BridgedMedia> pictures;

  /// What they tell in pictures for a day, and what they kept of it: each is a page of its own.
  final List<Found> stories;

  /// What an app can be told to do, with what each does.
  final List<(String, String)> commands;
  final List<ProfileLink> links;

  /// The lists it has (posts, replies, media, videos, feeds, packs, people, top, latest) and the one [hits] is of.
  final List<String> tabs;
  final String tab;

  /// The posts [about] answers, the first one first.
  final List<Found> above, hits;
  final String next;

  /// How to write to them: `start` (a chat opens), `first` (the network opens one only with a first message), empty: not possible.
  final String message;

  /// The one thing only the network itself can do, at [actUrl]: `install` or `join`.
  final String act, actUrl;

  /// Why something is not here: `server_closed`, `profile_closed` or `private` (posts only for the people they let in).
  final String note;

  factory FoundPage.fromJson(Map<String, dynamic> j) => FoundPage(
    about: j['about'] is Map ? Found.fromJson((j['about'] as Map).cast()) : null,
    banner: _str(j['banner']),
    facts: [for (final f in _maps(j['facts'])) (_str(f['key']), _int(f['value']))],
    tags: _strings(j['tags']),
    pictures: _medias(j['pictures']),
    stories: [for (final h in _maps(j['stories'])) Found.fromJson(h)],
    commands: [for (final c in _maps(j['commands'])) (_str(c['name']), _str(c['text']))],
    links: [for (final l in _maps(j['links'])) ProfileLink(label: _str(l['label']), url: _str(l['url']))],
    tabs: _strings(j['tabs']),
    tab: _str(j['tab']),
    above: [for (final h in _maps(j['above'])) Found.fromJson(h)],
    hits: [for (final h in _maps(j['hits'])) Found.fromJson(h)],
    next: _str(j['next']),
    message: _str(j['message']),
    act: _str(j['act']),
    actUrl: _str(j['act_url']),
    note: _str(j['note']),
  );
}

/// What is left of a network's search allowance.
class FindQuota {
  const FindQuota({
    this.total = 0,
    this.left = 0,
    this.resetAt = 0,
    this.stars = 0,
    this.free = false,
    this.premium = false,
  });
  final int total, left;

  /// When it is whole again (ms); 0 when the network did not say.
  final int resetAt;

  /// The price of one search after the allowance, in Telegram Stars.
  final int stars;

  /// This very query costs nothing.
  final bool free;

  /// The network answers this search only to paying accounts.
  final bool premium;

  factory FindQuota.fromJson(Map<String, dynamic> j) => FindQuota(
    total: _int(j['total']),
    left: _int(j['left']),
    resetAt: _int(j['reset_at']),
    stars: _int(j['stars']),
    free: j['free'] == true,
    premium: j['premium'] == true,
  );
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
    hits: [
      for (final h in (j['hits'] as List? ?? const []))
        if (h is Map) Found.fromJson(h.cast()),
    ],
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

/// The messages of one chat that hold some words, newest first.
class ChatMatches {
  const ChatMatches({this.messages = const [], this.next = '', this.until = 0});
  final List<BridgedMessage> messages;

  /// Asks for more, or for a look further back; empty at the start of the chat.
  final String next;

  /// How far back the chat was read (ms) where the network has no search of its own; 0 where it searched the whole chat.
  final int until;

  factory ChatMatches.fromJson(Map<String, dynamic> j) => ChatMatches(
    messages: [
      for (final m in (j['messages'] as List? ?? const []))
        if (m is Map) BridgedMessage.fromJson(m.cast()),
    ],
    next: _str(j['next']),
    until: (j['until'] as num? ?? 0).toInt(),
  );
}

/// Members of a group whose names hold some words.
class MemberPage {
  const MemberPage({this.members = const [], this.next = ''});
  final List<GroupMember> members;
  final String next;

  factory MemberPage.fromJson(Map<String, dynamic> j) => MemberPage(
    members: [
      for (final m in (j['members'] as List? ?? const []))
        if (m is Map) GroupMember.fromJson(m.cast()),
    ],
    next: _str(j['next']),
  );
}
