import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/layout/breakpoints.dart';

import '../../app_dependencies.dart';
import '../../core/l10n/l10n.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_shape.dart';
import '../../data/models/bot.dart';
import '../../data/models/post.dart';
import '../../data/models/space.dart';
import '../../shared/widgets/bot_avatar.dart';
import '../../shared/widgets/glass_surface.dart';
import '../assistant/assistant_common.dart';
import '../assistant/tasks_panel.dart';
import '../home/presentation/workspace_entry.dart' as entry;
import '../../core/network/messenger_api.dart';
import '../../data/models/messenger_find.dart';
import '../messenger/presentation/chat_page.dart';
import '../search_feed/presentation/rich_post_parser.dart' show markupPreview;
import 'explore_market.dart' as store;
import 'explore_text.dart';
import 'network/network_results.dart';
import 'network/network_search.dart';
import 'today_controller.dart';

/// What the Explore search can be narrowed to. [all] searches every kind and
/// groups the answers; the others show only their own kind.
enum ExploreScope {
  all,
  people,
  spaces,
  chats,
  channels,
  messages,
  media,
  posts,
  bots,
  agents,
  apps,
  themes,
  tasks,
}

String exploreScopeLabel(BuildContext context, ExploreScope s) => switch (s) {
  ExploreScope.all => exploreText(context, 'All', 'همه'),
  ExploreScope.people => exploreText(context, 'People', 'افراد'),
  ExploreScope.spaces => exploreText(context, 'Spaces', 'فضاها'),
  ExploreScope.chats => exploreText(context, 'Chats', 'گفتگوها'),
  ExploreScope.posts => exploreText(context, 'Posts', 'پست‌ها'),
  ExploreScope.channels => exploreText(context, 'Channels & groups', 'کانال‌ها و گروه‌ها'),
  ExploreScope.messages => exploreText(context, 'Messages', 'پیام‌ها'),
  ExploreScope.media => exploreText(context, 'Media', 'رسانه'),
  ExploreScope.bots => exploreText(context, 'Bots & mini apps', 'ربات‌ها و مینی‌اپ‌ها'),
  ExploreScope.agents => exploreText(context, 'Agents', 'عامل‌ها'),
  ExploreScope.apps => exploreText(context, 'Apps', 'برنامه‌ها'),
  ExploreScope.themes => exploreText(context, 'Themes', 'پوسته‌ها'),
  ExploreScope.tasks => exploreText(context, 'Tasks', 'کارها'),
};

/// What a scope asks the person's messengers for, in the order it is shown. Empty: that scope is Buddy's own.
List<String> findKindsOf(ExploreScope s) => switch (s) {
  ExploreScope.all => const [FindKinds.people, FindKinds.channels, FindKinds.groups, FindKinds.bots, FindKinds.apps, FindKinds.messages, FindKinds.posts],
  ExploreScope.people => const [FindKinds.people],
  ExploreScope.channels => const [FindKinds.channels, FindKinds.groups, FindKinds.servers, FindKinds.feeds, FindKinds.packs],
  ExploreScope.messages => const [FindKinds.messages],
  ExploreScope.media => const [FindKinds.media],
  ExploreScope.posts => const [FindKinds.posts],
  ExploreScope.bots => const [FindKinds.apps, FindKinds.bots],
  _ => const [],
};

/// The tab that shows all of a kind.
ExploreScope _scopeOfKind(String kind) => ExploreScope.values.firstWhere((s) => s != ExploreScope.all && findKindsOf(s).contains(kind), orElse: () => ExploreScope.all);

/// One search answer, whatever kind it is.
class ExploreHit {
  const ExploreHit({
    required this.scope,
    required this.title,
    this.subtitle = '',
    this.id = '',
    this.avatar = '',
    this.payload,
  });
  final ExploreScope scope;
  final String title;
  final String subtitle;
  final String id;
  final String avatar;

  /// The record it came from: a chat, a post, a market listing, a task...
  final Object? payload;
}

/// The Explore page's search state: the text, the scope and the answers,
/// fetched (debounced) from the same services the Explore panel uses.
class ExploreSearchController extends ChangeNotifier {
  ExploreSearchController(this.dependencies, {required this.today}) {
    final repo = dependencies.messengers, api = dependencies.messengerApi;
    if (repo != null && api is MessengerFinder) {
      network = NetworkSearch(repo, api as MessengerFinder)..addListener(notifyListeners);
      // Explore may be the first page opened: which networks there are is asked here too.
      if (repo.available == null) unawaited(repo.init());
    }
  }

  /// The search in the person's messengers; null when this node or build has none.
  NetworkSearch? network;

  static const _networkOnly = {ExploreScope.channels, ExploreScope.messages, ExploreScope.media, ExploreScope.bots};

  /// The scopes that lead somewhere: a tab only messengers can fill shows when one of them can.
  List<ExploreScope> get scopes => [
    for (final s in ExploreScope.values)
      if (!_networkOnly.contains(s) ||
          s == _scope ||
          (network?.offers({...findKindsOf(s)}) ?? false) ||
          (s == ExploreScope.messages && (dependencies.messengers?.hasAccounts ?? false)))
        s,
  ];

  /// The person pressed search: the words go to the messengers too.
  void submit() => network?.submit();

  final AppDependencies dependencies;
  final TodayController today;

  static const _perGroup = 3;
  static const _perScope = 20;

  String _query = '';
  ExploreScope _scope = ExploreScope.all;
  Map<ExploreScope, List<ExploreHit>> results = const {};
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
  bool get active => _query.trim().isNotEmpty || _scope != ExploreScope.all;

  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    network?.dispose();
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
    _look();
    _schedule(immediate: true);
    notifyListeners();
  }

  void clear() {
    _debounce?.cancel();
    _generation++;
    _query = '';
    _scope = ExploreScope.all;
    network?.clear();
    results = const {};
    loading = false;
    failed = false;
    notifyListeners();
  }

  void _look() => network?.look(_query, {if (active) ...findKindsOf(_scope)});

  void _schedule({bool immediate = false}) {
    _debounce?.cancel();
    if (!active) {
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
    final kinds = scope == ExploreScope.all
        ? ExploreScope.values.where((s) => s != ExploreScope.all).toList()
        : [scope];
    final out = <ExploreScope, List<ExploreHit>>{};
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
    results = out;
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
    ExploreScope kind,
    String q,
    int limit,
  ) async {
    final service = dependencies.service;
    switch (kind) {
      case ExploreScope.people:
        final users = await service.searchUsers(q, limit: limit, offset: 0);
        return [
          for (final u in users)
            ExploreHit(
              scope: kind,
              title: u.handle,
              subtitle: '@${u.handle}',
              id: u.id,
              avatar: u.avatar,
            ),
        ];
      case ExploreScope.spaces:
        final spaces = await service.searchSpaces(q, limit: limit, offset: 0);
        return [
          for (final sp in spaces)
            ExploreHit(
              scope: kind,
              title: '${sp['name'] ?? ''}',
              id: '${sp['id'] ?? ''}',
              subtitle: sp['member'] == false
                  ? _t('Public space', 'فضای عمومی')
                  : _t('Your space', 'فضای شما'),
              avatar: '${sp['avatar'] ?? ''}',
              payload: sp,
            ),
        ];
      case ExploreScope.chats:
        final chats = await service.fetchChats(kind: 'direct', query: q);
        return [
          for (final c in chats.take(limit))
            ExploreHit(
              scope: kind,
              title: c.title,
              id: c.spaceId,
              subtitle: c.lastBody.isEmpty ? '' : markupPreview(c.lastBody),
              avatar: c.peer?.avatar ?? '',
              payload: c,
            ),
        ];
      case ExploreScope.posts:
        final posts = await service.searchPosts(
          q,
          following: true,
          limit: limit,
          offset: 0,
        );
        return [
          for (final p in posts)
            ExploreHit(
              scope: kind,
              title: _firstLine(p.body),
              id: p.id,
              subtitle: _t('From your Following feed', 'از فید دنبال‌شده‌ها'),
              payload: p,
            ),
        ];
      case ExploreScope.agents:
      case ExploreScope.apps:
      case ExploreScope.themes:
        final listings = await service.fetchMarket(
          type: switch (kind) {
            ExploreScope.apps => 'tool',
            ExploreScope.themes => 'theme',
            _ => 'agent',
          },
          query: q,
          limit: limit,
          offset: 0,
        );
        return [
          for (final l in listings)
            ExploreHit(
              scope: kind,
              title: l.name,
              id: l.botId,
              subtitle: [
                switch (kind) {
                  ExploreScope.apps => _t('App', 'برنامه'),
                  ExploreScope.themes => _t('Theme', 'پوسته'),
                  _ => _t('Agent', 'عامل'),
                },
                if (l.installs > 0) '${l.installs}',
                if (l.description.isNotEmpty) l.description,
              ].join(' · '),
              avatar: l.avatar,
              payload: l,
            ),
        ];
      case ExploreScope.tasks:
        final needle = q.toLowerCase();
        bool hit(String? a, [String? b]) =>
            needle.isEmpty ||
            (a ?? '').toLowerCase().contains(needle) ||
            (b ?? '').toLowerCase().contains(needle);
        return [
          for (final a in today.approvals)
            if (hit('${a['summary']}', '${a['agent_name']}'))
              ExploreHit(
                scope: kind,
                title: '${a['summary'] ?? ''}',
                subtitle: _t(
                  'Needs you · ${a['agent_name'] ?? ''}',
                  'نیاز به شما · ${a['agent_name'] ?? ''}',
                ),
                id: '${a['id']}',
                payload: {'approval': a},
              ),
          for (final t in today.tasks)
            if (hit('${t['title']}', '${t['summary']}'))
              ExploreHit(
                scope: kind,
                title: '${t['title'] ?? ''}',
                subtitle: '${t['status']}'.replaceAll('_', ' '),
                id: '${t['id']}',
                payload: {'task': t},
              ),
        ].take(limit).toList();
      case ExploreScope.all:
      case ExploreScope.channels:
      case ExploreScope.messages:
      case ExploreScope.media:
      case ExploreScope.bots:
        return const [];
    }
  }

  static String _firstLine(String body) {
    final line = body
        .split('\n')
        .map((l) => l.replaceAll(RegExp(r'^[#>*\-\s]+'), '').trim())
        .firstWhere((l) => l.isNotEmpty, orElse: () => 'Post');
    return line.length > 90 ? '${line.substring(0, 90)}…' : line;
  }
}

/// The pill-shaped search field with its scope chips, as the page's header.
class ExploreSearchHeader extends StatefulWidget {
  const ExploreSearchHeader({
    super.key,
    required this.controller,
    required this.onAsk,
    this.focusNode,
    this.crest,
    this.below,
  });

  final ExploreSearchController controller;
  final ValueChanged<String> onAsk;
  final FocusNode? focusNode;

  /// Shown above a larger field while nothing is being searched (the
  /// assistant's avatar and greeting).
  final Widget? crest;

  /// Shown under the field while nothing is being searched (suggestions).
  final Widget? below;

  @override
  State<ExploreSearchHeader> createState() => _ExploreSearchHeaderState();
}

class _ExploreSearchHeaderState extends State<ExploreSearchHeader> {
  final _field = TextEditingController();
  // Keeps the field's text and focus when the page swaps between the
  // landing layout and the results layout.
  final _pillKey = GlobalKey();
  final _chosenKey = GlobalKey();
  ExploreScope _shownScope = ExploreScope.all;
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _field.dispose();
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  /// Keeps the field in step when the page clears the search itself.
  void _sync() {
    if (_field.text != widget.controller.query) {
      _field.text = widget.controller.query;
    }
    if (mounted) setState(() {});
    if (_shownScope != widget.controller.scope) {
      _shownScope = widget.controller.scope;
      // A scope chosen from somewhere else (a shortcut, "Show all") may have its chip off the row's edge.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final chip = _chosenKey.currentContext;
        if (chip != null && chip.mounted) unawaited(Scrollable.ensureVisible(chip, alignment: .5, duration: const Duration(milliseconds: 220)));
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    widget.controller.persian =
        Localizations.localeOf(context).languageCode == 'fa';
    final c = widget.controller;
    final scheme = Theme.of(context).colorScheme;
    if (!c.active && (widget.crest != null || widget.below != null)) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.crest != null) widget.crest!,
          KeyedSubtree(key: _pillKey, child: _pill(context, large: true)),
          if (widget.below != null) widget.below!,
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: KeyedSubtree(
                key: _pillKey,
                child: _pill(context, large: false),
              ),
            ),
            if (c.active)
              TextButton(
                onPressed: () {
                  c.clear();
                  _field.clear();
                  _focus.unfocus();
                },
                child: Text(exploreText(context, 'Cancel', 'انصراف')),
              ),
          ],
        ),
        const SizedBox(height: 11),
        SizedBox(
          height: 34,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final s in c.scopes) ...[
                  if (s != ExploreScope.all) const SizedBox(width: 7),
                  ChoiceChip(
                    key: c.scope == s ? _chosenKey : null,
                    label: Text(exploreScopeLabel(context, s)),
                    selected: c.scope == s,
                    showCheckmark: false,
                    onSelected: (_) => c.setScope(s),
                    labelStyle: TextStyle(
                      fontSize: 12.5,
                      fontWeight: FontWeight.w600,
                      color: c.scope == s
                          ? scheme.onPrimary
                          : scheme.onSurfaceVariant,
                    ),
                    selectedColor: scheme.primary,
                    backgroundColor: scheme.surfaceContainerHigh,
                    side: BorderSide(
                      color: c.scope == s
                          ? scheme.primary
                          : scheme.outlineVariant,
                    ),
                    shape: const StadiumBorder(),
                    visualDensity: VisualDensity.compact,
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _pill(BuildContext context, {required bool large}) {
    final c = widget.controller;
    final scheme = Theme.of(context).colorScheme;
    final focused = _focus.hasFocus || c.active;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: scheme.surfaceContainerHighest.withValues(alpha: .55),
        borderRadius: BorderRadius.circular(large ? 30 : 26),
        border: Border.all(
          color: focused ? scheme.primary : scheme.outlineVariant,
          width: focused ? 1.5 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: scheme.primary.withValues(alpha: .10),
            blurRadius: 20,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          const SizedBox(width: 16),
          Icon(
            Icons.search_rounded,
            size: large ? 24 : 21,
            color: scheme.onSurfaceVariant,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: TextField(
              key: const ValueKey('explore-search-field'),
              controller: _field,
              focusNode: _focus,
              onChanged: c.setQuery,
              onSubmitted: (_) => c.submit(),
              onTap: () => setState(() {}),
              textInputAction: TextInputAction.search,
              style: TextStyle(fontSize: large ? 16 : 14.5),
              decoration: InputDecoration(
                isCollapsed: true,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                filled: false,
                contentPadding: EdgeInsets.symmetric(vertical: large ? 19 : 16),
                hintText: exploreText(
                  context,
                  'Search Buddy, or ask…',
                  'در بادی جستجو کنید یا بپرسید…',
                ),
                hintStyle: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          ),
          if (c.query.isNotEmpty)
            IconButton(
              tooltip: exploreText(context, 'Clear', 'پاک کردن'),
              onPressed: () {
                c.setQuery('');
                _field.clear();
              },
              icon: const Icon(Icons.close_rounded, size: 18),
            )
          else if (!AppWindowScope.supportingPane(context))
            // Where the assistant is a pane of its own beside the page, "Ask" would only open it a second time.
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 10),
              child: _AskTag(onTap: () => widget.onAsk(c.query.trim())),
            ),
        ],
      ),
    );
  }
}

class _AskTag extends StatelessWidget {
  const _AskTag({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
        decoration: BoxDecoration(
          color: scheme.primary.withValues(alpha: .12),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.auto_awesome_rounded, size: 12, color: scheme.primary),
            const SizedBox(width: 4),
            Text(
              exploreText(context, 'Ask', 'بپرس'),
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                color: scheme.primary,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// The answers: an "Ask Buddy" row, then one card per kind of answer, each
/// card a vertical list.
class ExploreResults extends StatelessWidget {
  const ExploreResults({
    super.key,
    required this.controller,
    required this.dependencies,
    required this.onAsk,
    this.onOpenSpace,
  });

  final ExploreSearchController controller;
  final AppDependencies dependencies;
  final ValueChanged<String> onAsk;
  final ValueChanged<String>? onOpenSpace;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final scheme = Theme.of(context).colorScheme;
      final q = controller.query.trim();
      final groups = _groups(context);
      final net = controller.network;
      final kinds = findKindsOf(controller.scope);
      final overview = controller.scope == ExploreScope.all;
      final networked = net != null && kinds.isNotEmpty && net.offers({...kinds});
      final found = networked && (net.busy || net.slotsOf({...kinds}).any((s) => s.state != FindState.idle));
      final showsKept = net != null && net.kept.isNotEmpty && (overview || controller.scope == ExploreScope.messages);
      final empty = groups.every((g) => g.hits.isEmpty);
      // Messengers were asked and every one of them came back with nothing.
      final nothing = found && !net.busy && net.hitsOf({...kinds}).isEmpty && net.slotsOf({...kinds}).every((s) => s.state == FindState.done && (s.asked || !s.offer.quota));
      // Something else on the page answers, or is about to be asked, so "no results" would be wrong.
      final quiet = showsKept || (found && !nothing) || (networked && net.submitted == null);
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (q.isNotEmpty) _AskRow(query: q, onAsk: onAsk),
          if (networked) NetworkBar(search: net, dependencies: dependencies),
          if (networked) FindFilters(search: net),
          if (controller.loading && empty && !quiet)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 36),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (empty && !quiet)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 36),
              child: Text(
                controller.failed
                    ? exploreText(
                        context,
                        'Search is unavailable right now.',
                        'جستجو فعلاً در دسترس نیست.',
                      )
                    : q.isEmpty
                    ? exploreText(
                        context,
                        'Type to search this kind.',
                        'برای جستجو چیزی بنویسید.',
                      )
                    : exploreText(
                        context,
                        'No results for “$q”.',
                        'نتیجه‌ای برای «$q» نیست.',
                      ),
                textAlign: TextAlign.center,
                style: TextStyle(color: scheme.onSurfaceVariant),
              ),
            ),
          for (final g in groups)
            if (g.hits.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsetsDirectional.fromSTEB(4, 16, 4, 6),
                child: Text(
                  g.label.toUpperCase(),
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                    letterSpacing: .8,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              GlassSurface(
                borderRadius: AppShape.borderRadius(context, 20),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  child: Column(
                    children: [
                      for (var i = 0; i < g.hits.length; i++) ...[
                        if (i > 0)
                          Divider(height: 1, color: scheme.outlineVariant),
                        _HitRow(
                          hit: g.hits[i],
                          dependencies: dependencies,
                          controller: controller,
                          onOpenSpace: onOpenSpace,
                        ),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          if (showsKept)
            KeptSection(
              search: net,
              dependencies: dependencies,
              query: q,
              brief: overview,
              onAll: () => controller.setScope(ExploreScope.messages),
            ),
          if (networked)
            NetworkSections(
              search: net,
              dependencies: dependencies,
              kinds: kinds,
              brief: overview,
              onShowKind: (k) => controller.setScope(_scopeOfKind(k)),
            ),
        ],
      );
    },
  );

  List<_Group> _groups(BuildContext context) {
    final r = controller.results;
    List<ExploreHit> of(List<ExploreScope> kinds) => [
      for (final k in kinds) ...?r[k],
    ];
    if (controller.scope != ExploreScope.all) {
      return [
        _Group(
          exploreScopeLabel(context, controller.scope),
          of([controller.scope]),
        ),
      ];
    }
    return [
      _Group(
        exploreText(context, 'Your tasks', 'کارهای شما'),
        of([ExploreScope.tasks]),
      ),
      _Group(
        exploreText(
          context,
          'Agents & apps · Store',
          'عامل‌ها و برنامه‌ها · فروشگاه',
        ),
        of([ExploreScope.agents, ExploreScope.apps, ExploreScope.themes]),
      ),
      _Group(
        exploreText(context, 'People & spaces', 'افراد و فضاها'),
        of([ExploreScope.people, ExploreScope.spaces]),
      ),
      _Group(
        exploreText(context, 'Chats & posts', 'گفتگوها و پست‌ها'),
        of([ExploreScope.chats, ExploreScope.posts]),
      ),
    ];
  }
}

class _Group {
  const _Group(this.label, this.hits);
  final String label;
  final List<ExploreHit> hits;
}

class _AskRow extends StatelessWidget {
  const _AskRow({required this.query, required this.onAsk});
  final String query;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: scheme.primary.withValues(alpha: .08),
        shape: RoundedRectangleBorder(
          borderRadius: AppShape.borderRadius(context, 18),
          side: BorderSide(color: scheme.primary),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('explore-ask-row'),
          onTap: () => onAsk(query),
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                Icon(Icons.auto_awesome_rounded, color: scheme.primary),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        exploreText(
                          context,
                          'Ask Buddy: “$query”',
                          'از بادی بپرسید: «$query»',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        exploreText(
                          context,
                          'Answer from your chats, tasks & files',
                          'پاسخ از گفتگوها، کارها و فایل‌های شما',
                        ),
                        style: TextStyle(
                          fontSize: 11.5,
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HitRow extends StatelessWidget {
  const _HitRow({
    required this.hit,
    required this.dependencies,
    required this.controller,
    this.onOpenSpace,
  });

  final ExploreHit hit;
  final AppDependencies dependencies;
  final ExploreSearchController controller;
  final ValueChanged<String>? onOpenSpace;

  MarketListing? get _listing =>
      hit.payload is MarketListing ? hit.payload as MarketListing : null;

  bool get _installed =>
      _listing != null && controller.installedBotIds.contains(_listing!.botId);

  Future<void> _open(BuildContext context) async {
    final p = hit.payload;
    switch (hit.scope) {
      case ExploreScope.chats:
        if (p is ChatSummary) await showChat(context, dependencies, p);
      case ExploreScope.posts:
        if (p is SocialPost) {
          await entry.showExplorePost(context, dependencies, p);
        }
      case ExploreScope.people:
        await entry.showExploreEntity(
          context,
          dependencies,
          section: 'Users',
          title: hit.title,
          id: hit.id,
        );
      case ExploreScope.spaces:
        final member = p is Map && p['member'] != false;
        if (member && onOpenSpace != null) {
          onOpenSpace!(hit.title);
        } else {
          await entry.showExploreEntity(
            context,
            dependencies,
            section: 'Spaces',
            title: hit.title,
            id: hit.id,
          );
        }
      case ExploreScope.agents:
      case ExploreScope.apps:
        await entry.showExploreEntity(
          context,
          dependencies,
          section: hit.scope == ExploreScope.apps ? 'Apps' : 'Agents',
          title: hit.title,
          id: hit.id,
        );
      case ExploreScope.themes:
        break;
      case ExploreScope.tasks:
        await showTasksPanel(context, dependencies);
        await controller.today.load();
      default:
        break;
    }
  }

  Future<void> _primary(BuildContext context) async {
    final listing = _listing;
    switch (hit.scope) {
      case ExploreScope.agents:
      case ExploreScope.apps:
        if (listing == null) return;
        if (_installed) return _open(context);
        if (await store.addListing(context, dependencies, listing)) {
          controller.markInstalled(listing.botId);
        }
      case ExploreScope.themes:
        if (listing != null) {
          await store.applyListingTheme(context, dependencies, listing);
        }
      case ExploreScope.tasks:
        final p = hit.payload;
        if (p is Map && p['approval'] is Map) {
          final out = await runAction(
            context,
            dependencies,
            'governance',
            'approval_answer',
            {'id': hit.id, 'answer': 'once'},
          );
          if (out != null) {
            await controller.today.load();
            await controller.reload();
          }
        } else if (p is Map &&
            p['task'] is Map &&
            p['task']['status'] == 'suggested') {
          final out = await runAction(
            context,
            dependencies,
            'proactive',
            'task_start',
            {'id': hit.id},
          );
          if (out != null) {
            await controller.today.load();
            await controller.reload();
          }
        } else {
          await _open(context);
        }
      default:
        await _open(context);
    }
  }

  String? _action(BuildContext context) {
    switch (hit.scope) {
      case ExploreScope.agents:
      case ExploreScope.apps:
        return _installed
            ? exploreText(context, 'Open', 'باز کردن')
            : exploreText(context, 'Get', 'دریافت');
      case ExploreScope.themes:
        return exploreText(context, 'Apply', 'اعمال');
      case ExploreScope.tasks:
        final p = hit.payload;
        if (p is Map && p['approval'] is Map) {
          return exploreText(context, 'Approve', 'تأیید');
        }
        if (p is Map &&
            p['task'] is Map &&
            p['task']['status'] == 'suggested') {
          return context.l10n.start;
        }
        return null;
      default:
        return null;
    }
  }

  Widget _leading(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const size = 38.0;
    switch (hit.scope) {
      case ExploreScope.agents:
      case ExploreScope.apps:
        return BotAvatar.fromFields(
          id: hit.id.isEmpty ? hit.title : hit.id,
          name: hit.title,
          kind: hit.scope == ExploreScope.apps ? 'tool' : 'agent',
          avatar: hit.avatar,
          radius: size / 2,
        );
      case ExploreScope.tasks:
        final approval =
            hit.payload is Map && (hit.payload as Map)['approval'] is Map;
        return _Badge(
          icon: approval
              ? Icons.verified_user_outlined
              : Icons.task_alt_rounded,
          color: AppColors.warningOf(context),
        );
      case ExploreScope.themes:
        return _Badge(icon: Icons.palette_outlined, color: scheme.tertiary);
      case ExploreScope.posts:
        return _Badge(icon: Icons.dynamic_feed_outlined, color: scheme.primary);
      case ExploreScope.spaces:
        return _Initial(text: hit.title, color: scheme.tertiary);
      default:
        return _Initial(text: hit.title, color: scheme.primary);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final action = _action(context);
    return InkWell(
      onTap: () => _open(context),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            _leading(context),
            const SizedBox(width: 11),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    hit.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  if (hit.subtitle.isNotEmpty)
                    Text(
                      hit.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11.5,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            if (action != null) ...[
              const SizedBox(width: 8),
              FilledButton.tonal(
                onPressed: () => _primary(context),
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 32),
                  padding: const EdgeInsets.symmetric(horizontal: 13),
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  shape: const StadiumBorder(),
                  textStyle: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                child: Text(action),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.icon, required this.color});
  final IconData icon;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .14),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Icon(icon, size: 19, color: color),
  );
}

class _Initial extends StatelessWidget {
  const _Initial({required this.text, required this.color});
  final String text;
  final Color color;
  @override
  Widget build(BuildContext context) => Container(
    width: 38,
    height: 38,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: color.withValues(alpha: .16),
      borderRadius: BorderRadius.circular(12),
    ),
    child: Text(
      text.isEmpty ? '?' : text.characters.first.toUpperCase(),
      style: TextStyle(fontWeight: FontWeight.w800, color: color),
    ),
  );
}
