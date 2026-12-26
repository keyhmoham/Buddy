import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/cache/read_cache.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/space.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/network_mark.dart';
import '../../../shared/rich_text/rich_post_parser.dart' show markupPreview;
import '../../../core/l10n/inline_text.dart';
import '../../messengers/presentation/found/network_results.dart';
import '../../messengers/presentation/found/network_search.dart';
import '../../assistant/presentation/today_controller.dart';

/// The tabs of the search. [all] shows the best answers of every kind; each of
/// the others shows all of its own.
enum ExploreScope { all, chats, people, channels, posts, apps }

String exploreScopeLabel(BuildContext context, ExploreScope s) => switch (s) {
  ExploreScope.all => exploreText(context, 'All', 'همه'),
  ExploreScope.chats => exploreText(context, 'Chats', 'گفتگوها'),
  ExploreScope.people => exploreText(context, 'People', 'افراد'),
  ExploreScope.channels => exploreText(context, 'Channels', 'کانال‌ها'),
  ExploreScope.posts => exploreText(context, 'Posts', 'پست‌ها'),
  ExploreScope.apps => exploreText(context, 'Apps', 'برنامه‌ها'),
};

/// What Buddy itself has answers of.
enum HitKind { chats, spaces, people, posts, agents, apps, themes, tasks }

/// Buddy's own kinds on a tab.
Set<HitKind> hitKindsOf(ExploreScope s) => switch (s) {
  ExploreScope.all => {...HitKind.values},
  ExploreScope.chats => const {HitKind.chats, HitKind.spaces},
  ExploreScope.people => const {HitKind.people},
  ExploreScope.channels => const {HitKind.spaces},
  ExploreScope.posts => const {HitKind.posts},
  ExploreScope.apps => const {HitKind.agents, HitKind.apps, HitKind.themes},
};

/// What a tab asks the person's messengers for, in the order it is shown.
List<String> findKindsOf(ExploreScope s) => switch (s) {
  ExploreScope.all => [
    for (final t in ExploreScope.values)
      if (t != ExploreScope.all) ...findKindsOf(t),
  ],
  ExploreScope.chats => const [FindKinds.joined, FindKinds.messages],
  ExploreScope.people => const [FindKinds.people],
  ExploreScope.channels => const [
    FindKinds.channels,
    FindKinds.groups,
    FindKinds.servers,
    FindKinds.feeds,
    FindKinds.packs,
  ],
  ExploreScope.posts => const [FindKinds.posts],
  ExploreScope.apps => const [FindKinds.apps, FindKinds.bots],
};

/// One search answer, whatever kind it is.
class ExploreHit {
  const ExploreHit({
    required this.kind,
    required this.title,
    this.subtitle = '',
    this.id = '',
    this.avatar = '',
    this.at,
    this.payload,
  });
  final HitKind kind;
  final String title;
  final String subtitle;
  final String id;
  final String avatar;

  /// When it was last busy, for a chat or a post.
  final DateTime? at;

  /// The record it came from: a chat, a post, a market listing, a task...
  final Object? payload;
}

/// The Explore page's search state: the text, the scope and the answers,
/// fetched (debounced) from the same services the Explore panel uses.
class ExploreSearchController extends ChangeNotifier {
  ExploreSearchController(this.dependencies, {required this.today}) {
    final repo = dependencies.messengers, api = dependencies.messengerApi;
    if (repo != null && api is MessengerFinder) {
      final finder = api as MessengerFinder;
      network = NetworkSearch(repo, finder)..addListener(notifyListeners);
      popular = NetworkSearch(repo, finder, choices: network)
        ..addListener(notifyListeners);
      // Explore may be the first page opened: which networks there are is asked here too.
      if (repo.available == null) unawaited(repo.init());
    }
  }

  /// The search in the person's messengers; null when this node or build has none.
  NetworkSearch? network;

  /// What the messengers show with no words asked, for the resting page. It
  /// asks the networks the person chose for [network].
  NetworkSearch? popular;

  Future<void> askPopular() async {
    await network?.restored;
    if (!_disposed) {
      popular?.look('', const {FindKinds.channels, FindKinds.feeds});
    }
  }

  /// What the Chats tab is narrowed to: everything ([allChats]), the messages
  /// ([FindKinds.messages]) or one kind of media.
  static const allChats = '';
  String _chats = allChats;
  String get chatFilter => _chats;

  /// The choices of the Chats tab; only the first when nothing can be searched.
  List<String> get chatFilters {
    const order = ['photo', 'video', 'file', 'link', 'gif', 'music', 'voice'];
    final offered = {
      for (final s in network?.sources ?? const <FindSource>[])
        for (final o in s.offers)
          if (o.kind == FindKinds.media) ...o.media,
    };
    return [
      allChats,
      if (dependencies.messengers?.hasAccounts ?? false) FindKinds.messages,
      for (final m in order)
        if (offered.contains(m)) m,
    ];
  }

  void setChatFilter(String f) {
    if (f == _chats) return;
    _chats = f;
    if (_onMedia) network?.setMedia(f);
    _look();
    notifyListeners();
  }

  bool get _onMedia => _chats != allChats && _chats != FindKinds.messages;

  /// What the messengers are asked for as the page stands.
  List<String> get findKinds => _scope != ExploreScope.chats || _chats == allChats
      ? findKindsOf(_scope)
      : [_onMedia ? FindKinds.media : _chats];

  /// Whether the page shows Buddy's own answers: not when it is narrowed to
  /// messages or media.
  bool get showsOwn => _scope != ExploreScope.chats || _chats == allChats;

  /// The person pressed search: the words go to the messengers too.
  void submit() => network?.submit();

  final AppDependencies dependencies;
  final TodayController today;

  /// One more than the page shows of a kind, to know whether there are more.
  static const _perGroup = 4;
  static const _perScope = 20;

  String _query = '';
  ExploreScope _scope = ExploreScope.all;
  Map<HitKind, List<ExploreHit>> results = const {};
  String _resultsFor = '';
  bool loading = false;
  bool failed = false;
  Set<String> installedBotIds = const {};
  Timer? _debounce;
  int _generation = 0;
  bool _disposed = false;

  /// Whether answers' own labels are written in Persian (set by the header).
  bool persian = false;
  String _t(String en, String fa) => persian ? fa : en;

  /// Remembers that [botId] is now one of the person's own bots.
  void markInstalled(String botId) {
    installedBotIds = {...installedBotIds, botId};
    notifyListeners();
  }

  String get query => _query;
  ExploreScope get scope => _scope;

  /// Whether the page shows answers instead of its resting content.
  bool get active =>
_open || !resting;

  /// Nothing is asked for yet: the page keeps its resting content.
  bool get resting => _query.trim().isEmpty && _scope == ExploreScope.all;

  /// The person is in the field, so the page is a search even with no words yet.
  bool _open = false;
  void open() {
    if (_open) return;
    _open = true;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    network?.dispose();
    popular?.dispose();
    super.dispose();
  }

  void setQuery(String value) {
    if (value == _query) return;
    _query = value;
    _look();
    _schedule();
    notifyListeners();
  }

  void setScope(ExploreScope s) {
    if (s == _scope) return;
    _scope = s;
    _chats = allChats;
    _look();
    _schedule(immediate: true);
    notifyListeners();
  }

  void clear() {
    _debounce?.cancel();
    _generation++;
    _query = '';
    _scope = ExploreScope.all;
    _chats = allChats;
    _open = false;
    network?.clear();
    results = const {};
    loading = false;
    failed = false;
    notifyListeners();
  }

  void _look() => network?.look(_query, {if (!resting) ...findKinds});

  void _schedule({bool immediate = false}) {
    _debounce?.cancel();
    if (resting) {
      _generation++;
      results = const {};
      loading = false;
      return;
    }
    loading = true;
    _debounce = Timer(
      immediate ? Duration.zero : const Duration(milliseconds: 280),
      () => unawaited(_run()),
    );
  }

  Future<void> reload() => _run();

  Future<void> _run() async {
    final generation = ++_generation;
    final q = _query.trim();
    final scope = _scope;
    final limit = scope == ExploreScope.all ? _perGroup : _perScope;
    final kinds = hitKindsOf(scope);
    final out = <HitKind, List<ExploreHit>>{};
    var anyFailed = false;
    await Future.wait([
      for (final kind in kinds)
        () async {
          try {
            out[kind] = await _fetch(kind, q, limit);
          } catch (_) {
            anyFailed = true;
            out[kind] = const [];
          }
        }(),
      _loadInstalled(),
    ]);
    if (_disposed || generation != _generation) return;
    // What other tabs answered to the same words stays, so an empty tab can
    // say where there is something.
    results = {if (_resultsFor == q) ...results, ...out};
    _resultsFor = q;
    failed = anyFailed && out.values.every((v) => v.isEmpty);
    loading = false;
    notifyListeners();
  }

  Future<void> _loadInstalled() async {
    if (installedBotIds.isNotEmpty) return;
    try {
      final mine = await dependencies.service.fetchBots();
      installedBotIds = {for (final b in mine) b.id};
    } catch (_) {}
  }

  Future<List<ExploreHit>> _fetch(
    HitKind kind,
    String q,
    int limit,
  ) async {
    final service = dependencies.service;
    switch (kind) {
      case HitKind.people:
        final users = await service.searchUsers(q, limit: limit, offset: 0);
        return [
          for (final u in users)
            ExploreHit(
              kind: kind,
              title: u.handle,
              subtitle: '@${u.handle}',
              id: u.id,
              avatar: u.avatar,
            ),
        ];
      case HitKind.spaces:
        final spaces = await service.searchSpaces(q, limit: limit, offset: 0);
        return [
          for (final sp in spaces)
            ExploreHit(
              kind: kind,
              title: '${sp['name'] ?? ''}',
              id: '${sp['id'] ?? ''}',
              subtitle: sp['member'] == false
                  ? _t('Public space', 'فضای عمومی')
                  : _t('Your space', 'فضای شما'),
              avatar: '${sp['avatar'] ?? ''}',
              payload: sp,
            ),
        ];
      case HitKind.chats:
        final theirs = _messengerChats(q);
        var own = const <ChatSummary>[];
        try {
          own = await service.fetchChats(kind: 'direct', query: q);
        } catch (_) {
          if (theirs.isEmpty) rethrow;
        }
        // The chat that was busy last is the likeliest one, on whatever network it is.
        final chats = [...own, ...theirs]
          ..sort((a, b) => (b.updatedAt ?? _never).compareTo(a.updatedAt ?? _never));
        return [
          for (final c in chats.take(limit))
            ExploreHit(
              kind: kind,
              title: c.title,
              id: c.isBridged ? c.roomId : c.spaceId,
              subtitle: c.lastBody.isEmpty
                  ? (c.isBridged ? networkName(c.network) : '')
                  : markupPreview(c.lastBody),
              avatar: c.peer?.avatar ?? '',
              at: c.updatedAt,
              payload: c,
            ),
        ];
      case HitKind.posts:
        final posts = await service.searchPosts(
          q,
          following: true,
          limit: limit,
          offset: 0,
        );
        return [
          for (final p in posts)
            ExploreHit(
              kind: kind,
              title: postAuthor(p, _t('Post', 'پست')),
              id: p.id,
              subtitle: _firstLine(p.body, _t('Post', 'پست')),
              avatar: p.authorAvatar,
              at: p.createdAt,
              payload: p,
            ),
        ];
      case HitKind.agents:
      case HitKind.apps:
      case HitKind.themes:
        final listings = await service.fetchMarket(
          type: switch (kind) {
            HitKind.apps => 'tool',
            HitKind.themes => 'theme',
            _ => 'agent',
          },
          query: q,
          limit: limit,
          offset: 0,
        );
        return [
          for (final l in listings)
            ExploreHit(
              kind: kind,
              title: l.name,
              id: l.botId,
              subtitle: [
                switch (kind) {
                  HitKind.apps => _t('App', 'برنامه'),
                  HitKind.themes => _t('Theme', 'پوسته'),
                  _ => _t('Agent', 'عامل'),
                },
                if (l.installs > 0)
                  persian ? persianDigits('${l.installs}') : '${l.installs}',
                if (l.description.isNotEmpty) l.description,
              ].join(' · '),
              avatar: l.avatar,
              payload: l,
            ),
        ];
      case HitKind.tasks:
        final needle = q.toLowerCase();
        bool hit(String? a, [String? b]) =>
            needle.isEmpty ||
            (a ?? '').toLowerCase().contains(needle) ||
            (b ?? '').toLowerCase().contains(needle);
        return [
          for (final t in today.tasks)
            if (hit('${t['title']}', '${t['summary']}'))
              ExploreHit(
                kind: kind,
                title: '${t['title'] ?? ''}',
                subtitle: _taskStatus('${t['status']}'),
                id: '${t['id']}',
                payload: {'task': t},
              ),
        ].take(limit).toList();
    }
  }

  String _taskStatus(String status) => switch (status) {
    'needs_input' => _t('Needs input', 'منتظر پاسخ شما'),
    'ready_for_review' => _t('Ready for review', 'آماده‌ی بررسی'),
    'failed' => _t('Failed', 'ناموفق'),
    'working' => _t('Working', 'در حال انجام'),
    'suggested' => _t('Suggested', 'پیشنهادی'),
    'resolved' => _t('Done', 'انجام‌شده'),
    _ => _t('Task', 'کار'),
  };

  static final _never = DateTime.fromMillisecondsSinceEpoch(0);

  /// The chats of the person's messengers whose names hold the words, from the list this device already has.
  List<ChatSummary> _messengerChats(String q) {
    final repo = dependencies.messengers;
    if (repo == null) return const [];
    return [
      for (final c in repo.chats)
        if (ReadCache.holdsWords('${c.title} ${c.workspace}', q))
          summaryOfBridged(c, imageUrl: repo.api.mediaUrlNow(c.avatar) ?? ''),
    ];
  }

  static String _firstLine(String body, String none) =>
      postLine(body, none: none);
}

/// The first line of a post that says something, without its markup.
String postLine(String body, {String none = ''}) {
    final line = body
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#>*\-\s]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => none);
    return line.length > 90 ? '${line.substring(0, 90)}…' : line;
}

/// Who wrote [p], as the node told it.
String postAuthor(SocialPost p, String none) =>
    [p.authorName, p.authorHandle].firstWhere((s) => s.isNotEmpty, orElse: () => none);

/// What stays at the top of Explore: the field, and while something is being
/// searched the filter, Cancel, and the tabs under them.
class ExploreSearchHeader extends StatefulWidget {
  const ExploreSearchHeader({
    super.key,
    required this.controller,
    required this.dependencies,
    this.focusNode,
    this.title,
  });

  final ExploreSearchController controller;
  final AppDependencies dependencies;
  final FocusNode? focusNode;

  /// Shown above the field while nothing is being searched.
  final Widget? title;

  @override
  State<ExploreSearchHeader> createState() => _ExploreSearchHeaderState();
}

class _ExploreSearchHeaderState extends State<ExploreSearchHeader> {
  final _field = TextEditingController();
  // Keeps the field's text and focus when the page swaps between its resting
  // layout and the results.
  final _pillKey = GlobalKey();
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    _focus.addListener(_focused);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _focus.removeListener(_focused);
    _field.dispose();
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  void _focused() {
    if (_focus.hasFocus) widget.controller.open();
  }

  /// Keeps the field in step when the page clears the search itself.
  void _sync() {
    if (_field.text != widget.controller.query) {
      _field.text = widget.controller.query;
    }
    if (mounted) setState(() {});
  }

  void _cancel() {
    _focus.unfocus();
    widget.controller.clear();
    _field.clear();
  }

  @override
  Widget build(BuildContext context) {
    widget.controller.persian =
        Localizations.localeOf(context).languageCode == 'fa';
    final c = widget.controller;
    final net = c.network;
    final field = KeyedSubtree(key: _pillKey, child: _pill(context));
    if (!c.active) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?widget.title,
          Row(children: [Expanded(child: field)]),
        ],
      );
    }
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: field),
            const SizedBox(width: 2),
            if (net != null && net.sources.isNotEmpty) ...[
              RoundAction(
                icon: AppIcons.filter,
                tooltip: exploreText(
                  context,
                  'Where to search',
                  'کجا جستجو شود',
                ),
                dot: net.chosen,
                onPressed: () => unawaited(
                  showAppSheet<void>(
                    context,
                    SourcesSheet(
                      search: net,
                      dependencies: widget.dependencies,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 2),
            ],
            TextButton(
              onPressed: _cancel,
              style: TextButton.styleFrom(
                foregroundColor: p.accentText,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w600,
                ),
              ),
              child: Text(exploreText(context, 'Cancel', 'انصراف')),
            ),
          ],
        ),
        const SizedBox(height: 4),
        SegmentedTabBar(
          key: const ValueKey('explore-scopes'),
          labels: [
            for (final s in ExploreScope.values) exploreScopeLabel(context, s),
          ],
          selectedIndex: c.scope.index,
          onTap: (i) => c.setScope(ExploreScope.values[i]),
          width: double.infinity,
        ),
        // The search is under way: a thin line, so nothing on the page moves.
        SizedBox(
          height: 4,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 1, 18, 1),
            child: c.loading || (net?.busy ?? false)
                ? const LinearProgressIndicator(
                    key: ValueKey('explore-progress'),
                    minHeight: 2,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  /// The app's own search field, the one Chats and the Store have.
  Widget _pill(BuildContext context) {
    final c = widget.controller;
    return SoftSearchField(
      key: const ValueKey('explore-search-field'),
      controller: _field,
      focusNode: _focus,
      textInputAction: TextInputAction.search,
      onChanged: c.setQuery,
      onSubmitted: (_) => c.submit(),
      hintText: exploreText(
        context,
        'Search or ask Buddy',
        'جستجو یا پرسش از بادی',
      ),
      trailing: c.query.isNotEmpty
          ? RoundAction(
              icon: AppIcons.close,
              iconSize: 20,
              tooltip: exploreText(context, 'Clear', 'پاک کردن'),
              onPressed: () {
                c.setQuery('');
                _field.clear();
              },
            )
          : null,
    );
  }
}
