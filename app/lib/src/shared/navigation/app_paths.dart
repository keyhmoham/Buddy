import '../../domain/models/chat_summary.dart';

/// The address of every page: what the browser shows, what a link leads to and
/// what a page is opened by (see `docs/routing.md`).
///
/// A new page gets its address here and its line in `app/router/`.
abstract final class AppPaths {
  // ---- signing in ----

  static const login = '/login';
  static const signup = '/signup';

  /// Where a company's sign-in page sends the person back to.
  static const ssoComplete = '/sso/complete';

  // ---- places: what the tabs of a phone and the rail of a wide window show ----

  /// The first place of the window: Chats on a phone, Explore on a wide one.
  static const home = '/';
  static const chats = '/chats';
  static const assistant = '/chats/assistant';
  static const newChat = '/chats/new';
  static const explore = '/explore';
  static const settings = '/settings';

  /// The list of the chats on its tab [tab], such as `rooms`, or
  /// `messengers/telegram` for the chats of one messenger.
  static String chatList([String tab = '']) => _part(chats, tab);

  /// The direct chat with the account [peer].
  static String direct(String peer) => _join(['chats', peer]);

  /// The chat [id] of the messenger [network].
  static String messengerChat(String network, String id) => _join(['chats', network, id]);

  // What opens over a chat of a messenger.
  static String chatProfile(String network, String id) => _join(['chats', network, id, 'profile']);
  static String chatPerson(String network, String id, String person) => _join(['chats', network, id, 'people', person]);
  static String chatSearch(String network, String id) => _join(['chats', network, id, 'search']);
  static String chatMedia(String network, String id, {bool links = false}) =>
      _join(['chats', network, id, links ? 'links' : 'media']);

  /// A space, on its feed or in the room [room], in its main conversation or in
  /// the thread [thread].
  static String space(String id, {String room = '', String thread = ''}) => _join([
    'chats',
    'spaces',
    id,
    if (room.isNotEmpty) ...[room, if (thread.isNotEmpty) thread],
  ]);

  static String chat(ChatSummary chat) => switch (chat) {
    ChatSummary(saved: true) => assistant,
    ChatSummary(isBridged: true) => messengerChat(chat.network, chat.roomId),
    ChatSummary(direct: true) => direct(chat.peer?.id ?? ''),
    _ => space(chat.spaceId, room: chat.roomId),
  };

  /// Explore, searched for [query] on its tab [tab]; [only] is what the tab is
  /// narrowed to.
  static String search({String query = '', String tab = '', String only = ''}) =>
      _join(['explore', if (tab.isNotEmpty) tab], {'q': query, 'only': only});

  /// [chat], a path of Chats, beside the results of Explore it was found in.
  static String besideExplore(String chat, {String query = '', String tab = '', String only = ''}) =>
      _join(['explore', ...Uri.parse(chat).pathSegments], {'q': query, 'tab': tab, 'only': only});

  /// A page of the settings by its name in the address, such as `appearance`.
  static String setting(String name) => _join(['settings', name]);

  /// The tab a theme pack adds to a phone's home.
  static String themeTab(String id) => _join(['tabs', id]);

  // ---- pages over a place: full screen on a phone, a panel on a wide window ----

  static String person(String id, {String handle = ''}) => _named('people', id, handle);
  static String agent(String id, {String name = '', String space = ''}) => _named('agents', id, name, space);
  static String app(String id, {String name = '', String space = ''}) => _named('apps', id, name, space);
  static String spaceProfile(String id, {String name = ''}) => _named('spaces', id, name);
  static String room(String id, {String name = '', String space = ''}) => _named('rooms', id, name, space);
  static String post(String id) => _join(['posts', id]);

  /// Whom the account [id] follows, or who follows it.
  static String follows(String id, {required bool following}) =>
      _join(['people', id, following ? 'following' : 'followers']);

  /// The profile of what a list or a search calls [title].
  ///
  /// [section] says what kind of thing it is, by the word its list has: Users,
  /// Agents, Apps, Spaces (or Workspaces) or Rooms. It is never shown, so it is
  /// not translated. Without an [id] it is looked for by its name, in the space
  /// [space] first.
  static String profile({required String section, String id = '', String title = '', String space = ''}) =>
      switch (section) {
        'Users' => person(id, handle: title),
        'Agents' => agent(id, name: title, space: space),
        'Apps' => app(id, name: title, space: space),
        'Spaces' || 'Workspaces' => spaceProfile(id, name: title),
        'Rooms' => room(id, name: title, space: space),
        _ => throw ArgumentError.value(section, 'section'),
      };

  // ---- what a space has, over whatever shows it ----

  /// What the agents of a room do and did, and what is planned in it.
  static String roomWork(String room, {required String space}) => _join(['rooms', room, 'work'], {'space': space});
  static String roomRoutines(String room, {required String space, String tab = ''}) =>
      _join(['rooms', room, 'routines', if (tab.isNotEmpty) tab], {'space': space});

  /// The space's computer; [full]: with the whole window for its screen.
  static String computer(String space, {bool full = false}) => _join(['spaces', space, 'computer', if (full) 'full']);

  /// The file at [path], `/workspace/…`, of the space.
  static String file(String space, String path) =>
      _join(['spaces', space, 'files', ...path.split('/').where((s) => s.isNotEmpty)]);

  /// The page [page] (`/v1/proxy/<id>/…`) that a program of the space serves.
  static String preview(String page, {String space = ''}) {
    final served = Uri.parse(page).pathSegments.skip(2).where((s) => s.isNotEmpty);
    return _join([
      if (space.isNotEmpty) ...['spaces', space],
      'previews',
      ...served,
    ]);
  }

  /// The page that [preview] made an address of.
  static String previewed(String served) => '/v1/proxy/$served${served.contains('/') ? '' : '/'}';

  /// The app [id] at work: in a space, or by itself.
  static String runningApp(String id, {String space = ''}) =>
      _join(space.isEmpty ? ['apps', id, 'run'] : ['spaces', space, 'apps', id]);

  /// What can be added to a space; [filter]: by how one signs in to it.
  static String addApp(String space, {String filter = ''}) =>
      _join(['spaces', space, 'add-app', if (filter.isNotEmpty) filter]);
  static String gadget(String id, {String space = '', String room = ''}) =>
      _join(['gadgets', id], {'space': space, 'room': room});
  static String spaceFeed(String space) => _join(['spaces', space, 'feed']);

  // ---- the person's own ----

  // The pages with tabs take the name of one; without it they open on their
  // first.

  static String store([String tab = '']) => _part('/store', tab);
  static const themes = '/themes';
  static String themeStudio([String tab = '']) => _part('/themes/studio', tab);
  static String myAgents([String tab = '']) => _part('/my-agents', tab);

  /// A talk with the agent [id], to try it.
  static String agentTalk(String id) => _join(['my-agents', id, 'chat']);
  static const music = '/music';
  static const musicPlayer = '/music/player';
  static const musicQueue = '/music/queue';

  /// What those the person follows posted: everywhere, or in one network.
  static String following([String network = '']) => _part('/following', network);
  static const channels = '/channels';
  static String tasks([String tab = '']) => _part('/tasks', tab);
  static const requests = '/requests';

  /// What is pinned: in the person's first space, or in the one with this id.
  static String widgets([String space = '']) => _part('/widgets', space);
  static const messengers = '/messengers';

  /// Connects an account of [network]; [onDevice]: its client runs on this
  /// device and not on the node.
  static String connect(String network, {bool onDevice = false}) =>
      _join(['messengers', 'connect', network], {'on': onDevice ? 'device' : ''});

  // ---- what the networks show ----

  // [login] names the account that is asked, where the person has several on
  // the network: a link to someone else goes without it.

  /// The page of something found on [network]: a person, a post, a server.
  static String found(String network, String kind, String id, {String tab = '', String login = ''}) =>
      _join(['found', network, kind, id, if (tab.isNotEmpty) tab], {'as': login});

  /// What is said under a post.
  static String postTalk(String network, String id, {String login = ''}) =>
      found(network, 'posts', id, tab: 'comments', login: login);

  /// The short videos, on the one with [id].
  static String reels({String network = '', String id = '', String login = ''}) => _join(
    [
      'reels',
      if (id.isNotEmpty) ...[network, id],
    ],
    {'as': login},
  );
  static String stories(String network, String id, {String login = ''}) =>
      _join(['stories', network, id], {'as': login});
  static String notifications([String tab = '']) => _part('/notifications', tab);
  static const devices = '/devices';
  static const setup = '/setup';
  static const sharedFolders = '/shared-folders';

  /// A page a theme pack adds to the app.
  static String themePage(String id) => _join(['pages', id]);

  /// The search over the whole of Tooti that Ctrl+K opens, or over one space,
  /// in the section [tab] of it, such as `users`.
  static String find({String query = '', String space = '', String tab = ''}) =>
      _join(['search', ...tab.split('/').where((s) => s.isNotEmpty)], {'q': query, 'space': space});

  /// A page of the wallet and the account's papers, such as `usage`.
  static String account([String area = 'wallet']) => _join(['account', area]);

  /// A page of the developer console or of the administration, by its name in
  /// the address; without one, the first.
  static String developer([String page = '']) => _join(['developer', if (page.isNotEmpty) page]);
  static String admin([String page = '']) => _join(['admin', if (page.isNotEmpty) page]);

  /// One person and one project in the administration, on the part [tab].
  static String adminUser(String id, {String tab = ''}) => _join(['admin', 'users', id, if (tab.isNotEmpty) tab]);
  static String adminProject(String id, {String tab = ''}) => _join(['admin', 'projects', id, if (tab.isNotEmpty) tab]);

  /// An organization of the developer API in the administration.
  static String adminOrg(String id) => _join(['admin', 'developer-api', id]);

  static const pricing = '/pricing';
  static const howItWorks = '/how-it-works';

  /// What a name of the app's own code looks like in an address: `API keys` is
  /// `api-keys`.
  static String slug(String name) =>
      name.toLowerCase().replaceAll('&', 'and').replaceAll(RegExp('[^a-z0-9]+'), '-').replaceAll(RegExp(r'^-|-$'), '');

  /// The name in an address that stands for an id nobody has: `@maya`.
  static ({String id, String name}) idOrName(String segment) =>
      segment.startsWith('@') ? (id: '', name: segment.substring(1)) : (id: segment, name: '');

  /// The part [tab] of the page at [page]: a name, or two with a `/` between.
  static String _part(String page, String tab) =>
      tab.isEmpty ? page : _join([...Uri.parse(page).pathSegments, ...tab.split('/')]);

  /// The address of a part of the page [at], by its [segments]; what the page
  /// was asked for stays.
  static String within(Uri at, List<String> segments) => _join(segments, at.queryParameters);

  static String _named(String kind, String id, String name, [String space = '']) =>
      _join([kind, id.isNotEmpty ? id : '@${name.replaceFirst('@', '')}'], {'space': space});

  static String _join(List<String> segments, [Map<String, String> query = const {}]) {
    final kept = {
      for (final MapEntry(:key, :value) in query.entries)
        if (value.isNotEmpty) key: value,
    };
    return '/${Uri(pathSegments: segments, queryParameters: kept.isEmpty ? null : kept)}';
  }
}
