import 'dart:async';

import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/space.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../assistant/presentation/assistant_common.dart';
import '../../assistant/presentation/tasks_panel.dart';
import '../../messengers/presentation/row_avatar.dart';
import '../../workspace/presentation/workspace_entry.dart' as entry;
import 'explore_market.dart' as store;
import 'explore_search.dart';
import '../../../core/l10n/inline_text.dart';
import '../../messengers/presentation/found/found_actions.dart';
import '../../messengers/presentation/found/found_sheets.dart';
import '../../messengers/presentation/found/network_results.dart';
import '../../messengers/presentation/found/network_search.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/widgets/chat_avatar.dart';

/// One answer as the page lists it, from Buddy ([ExploreHit]), from a messenger
/// ([FoundAt]) or from the messages this device keeps ([KeptMessage]).
typedef _Answer = Object;

/// The answers of a search: a card for each kind of thing, with Buddy's own and
/// the messengers' in one list.
class ExploreResults extends StatefulWidget {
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
  State<ExploreResults> createState() => _ExploreResultsState();
}

class _ExploreResultsState extends State<ExploreResults> {
  static const _brief = 3, _page = 8;
  final Map<String, int> _shown = {};
  String? _opening;
  String _for = '';

  ExploreSearchController get c => widget.controller;
  NetworkSearch? get net => c.network;
  FoundActions? _found;
  FoundActions get _actions =>
      _found ??= FoundActions(widget.dependencies, net!);

  bool get _all => c.scope == ExploreScope.all;

  static String _idOf(FoundAt f) =>
      '${f.source.key}:${f.hit.kind}:${f.hit.id}:${f.hit.message?.id ?? ''}';

  Future<void> _open(FoundAt f) async {
    if (_opening != null) return;
    setState(() => _opening = _idOf(f));
    try {
      await _actions.open(context, f);
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  // ── what there is ───────────────────────────────────────────────────────

  List<ExploreHit> _own(Iterable<HitKind> kinds) =>
      c.showsOwn ? [for (final k in kinds) ...?c.results[k]] : const [];

  List<FoundAt> _hits(String kind) =>
      c.findKinds.contains(kind) ? net?.hitsOf({kind}) ?? const [] : const [];

  /// The chat a found thing already is among the person's own, or ''.
  String _chatOf(FoundAt f) =>
      f.hit.chatId.isNotEmpty && net?.repo.chat(f.hit.chatId) != null
      ? f.hit.chatId
      : '';

  /// Names that begin with the words first; the rest keeps its order.
  List<_Answer> _bestFirst(List<_Answer> all) {
    final q = c.query.trim().toLowerCase();
    if (q.isEmpty) return all;
    bool starts(_Answer a) => switch (a) {
      ExploreHit(:final title) => title.toLowerCase().startsWith(q),
      FoundAt(:final hit) => hit.title.toLowerCase().startsWith(q),
      _ => false,
    };
    return [...all.where(starts), ...all.where((a) => !starts(a))];
  }

  /// Buddy's answers and the messengers', taking turns.
  static List<_Answer> _turns(List<_Answer> a, List<_Answer> b) => [
    for (var i = 0; i < a.length || i < b.length; i++) ...[
      if (i < a.length) a[i],
      if (i < b.length) b[i],
    ],
  ];

  /// The person's chats, spaces and servers whose names match, each once.
  List<_Answer> _chats() {
    final own = _own([HitKind.chats]);
    final ids = {for (final h in own) h.id};
    final joined = <FoundAt>[
      ..._hits(FindKinds.joined),
      // A channel the person is in already is one of their chats.
      if (_all)
        for (final k in const [FindKinds.channels, FindKinds.groups])
          for (final f in _hits(k))
            if (f.hit.joined || _chatOf(f).isNotEmpty) f,
    ];
    return [
      ...own,
      for (final h in _own([HitKind.spaces]))
        if (_isMember(h)) h,
      for (final f in joined)
        if (f.hit.chatId.isEmpty || ids.add(f.hit.chatId)) f,
    ];
  }

  static bool _isMember(ExploreHit h) =>
      h.payload is Map && (h.payload as Map)['member'] != false;

  /// Matching messages: this device's own and the messengers', newest first.
  List<_Answer> _messages() {
    final kept =
        c.findKinds.contains(FindKinds.messages) ||
            (net != null && (_all || c.scope == ExploreScope.chats) && c.showsOwn)
        ? net?.kept ?? const <KeptMessage>[]
        : const <KeptMessage>[];
    final seen = {for (final k in kept) '${k.chatId}/${k.message.id}'};
    final found = [
      for (final f in _hits(FindKinds.messages))
        if (seen.add('${f.hit.chatId}/${f.hit.message?.id}')) f,
    ];
    int at(_Answer a) => switch (a) {
      KeptMessage(:final message) => message.ts,
      FoundAt(:final hit) => hit.message?.ts ?? 0,
      _ => 0,
    };
    // Without a second list the order stays as it came.
    if (kept.isEmpty || found.isEmpty) return [...kept, ...found];
    return <_Answer>[...kept, ...found]..sort((a, b) => at(b).compareTo(at(a)));
  }

  List<_Answer> _channels(String kind) => [
    for (final f in _hits(kind))
      if (!_all || !(f.hit.joined || _chatOf(f).isNotEmpty)) f,
  ];

  List<_Answer> _people() => _bestFirst(
    _turns(_own([HitKind.people]), [
      for (final f in _hits(FindKinds.people))
        // On the first tab a person whose chat is listed is there already.
        if (!_all ||
            !_own([HitKind.chats]).any(
              (h) => h.id == f.hit.chatId && h.id.isNotEmpty,
            ))
          f,
    ]),
  );

  List<_Section> _sections(BuildContext context) {
    String t(String en, String fa) => inlineText(context, en, fa);
    final popular = c.query.trim().isEmpty;
    if (_all) {
      final chats = _chats(), messages = _messages();
      // Room for messages beside the chats when there are both.
      final named = messages.isEmpty ? chats.length : 2;
      return [
        _Section(
          net != null && net!.submitted == null
              ? t('Your chats', 'گفتگوهای شما')
              : t('Chats and messages', 'گفتگوها و پیام‌ها'),
          [...chats.take(named), ...messages, ...chats.skip(named)],
          tab: ExploreScope.chats,
        ),
        _Section(t('People', 'افراد'), _people(), tab: ExploreScope.people),
        _Section(
          t('Channels', 'کانال‌ها'),
          _bestFirst(
            _turns(
              [
                for (final k in findKindsOf(ExploreScope.channels))
                  ..._channels(k),
              ],
              [
                for (final h in _own([HitKind.spaces]))
                  if (!_isMember(h)) h,
              ],
            ),
          ),
          tab: ExploreScope.channels,
        ),
        _Section(
          t('Posts', 'پست‌ها'),
          _turns(_own([HitKind.posts]), _hits(FindKinds.posts)),
          tab: ExploreScope.posts,
          kinds: const [FindKinds.posts],
        ),
        _Section(
          t('Apps', 'برنامه‌ها'),
          _bestFirst(
            _turns(_own([HitKind.agents, HitKind.apps, HitKind.themes]), [
              ..._hits(FindKinds.apps),
              ..._hits(FindKinds.bots),
            ]),
          ),
          tab: ExploreScope.apps,
        ),
        _Section(t('Your tasks', 'کارهای شما'), _own([HitKind.tasks])),
      ];
    }
    _Section kind(String k) => _Section(
      findKindLabel(context, k, popular: popular),
      _channels(k),
      kinds: [k],
    );
    return switch (c.scope) {
      ExploreScope.chats => [
        if (c.showsOwn)
          _Section(
            t('Chats', 'گفتگوها'),
            _chats(),
            kinds: const [FindKinds.joined],
          ),
        if (c.findKinds.contains(FindKinds.media))
          kind(FindKinds.media)
        else
          _Section(
            t('Messages', 'پیام‌ها'),
            _messages(),
            kinds: const [FindKinds.messages],
          ),
      ],
      ExploreScope.people => [
        _Section(
          t('People', 'افراد'),
          _people(),
          kinds: const [FindKinds.people],
        ),
      ],
      ExploreScope.channels => [
        for (final k in findKindsOf(c.scope)) kind(k),
        _Section(t('Public spaces', 'فضاهای عمومی'), [
          for (final h in _own([HitKind.spaces]))
            if (!_isMember(h)) h,
        ]),
      ],
      ExploreScope.posts => [
        _Section(
          t('From those you follow', 'از دنبال‌شده‌ها'),
          _own([HitKind.posts]),
        ),
        kind(FindKinds.posts),
      ],
      _ => [
        for (final k in findKindsOf(c.scope)) kind(k),
        _Section(t('Agents', 'عامل‌ها'), _own([HitKind.agents])),
        _Section(t('Apps', 'برنامه‌ها'), _own([HitKind.apps])),
        _Section(t('Themes', 'پوسته‌ها'), _own([HitKind.themes])),
      ],
    };
  }

  /// The other tabs that have something for the same words.
  List<ExploreScope> _elsewhere() => [
    for (final s in ExploreScope.values)
      if (s != ExploreScope.all && s != c.scope)
        if (_ownOn(s) ||
            (net?.anyOf({...findKindsOf(s)}) ?? false) ||
            (s == ExploreScope.chats && (net?.kept.isNotEmpty ?? false)))
          s,
  ];

  bool _ownOn(ExploreScope s) => hitKindsOf(s).any(
    (k) => (c.results[k] ?? const []).any(
      (h) =>
          k != HitKind.spaces || _isMember(h) == (s == ExploreScope.chats),
    ),
  );

  // ── the page ────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: c, builder: (context, _) => _pageOf(context));

  Widget _pageOf(BuildContext context) {
    final q = c.query.trim();
    final key = '$q|${c.scope.name}|${c.chatFilter}';
    if (key != _for) {
      _for = key;
      _shown.clear();
    }
    final kinds = {...c.findKinds};
    final networked = net?.offers(kinds) ?? false;
    final waiting = networked && q.isNotEmpty && net!.submitted == null;
    final slots = networked ? net!.slotsOf(kinds) : const <FindSlot>[];
    final sections = _sections(context);
    final busy = c.loading || slots.any((s) => s.state == FindState.loading);
    final failed = <String, List<FindSlot>>{};
    for (final s in slots) {
      if (s.state == FindState.failed) (failed[s.source.key] ??= []).add(s);
    }
    final out = <Widget>[
      if (_all && q.isNotEmpty) _AskRow(query: q, onAsk: widget.onAsk),
      if (c.scope == ExploreScope.chats && c.chatFilters.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ChoiceChips(
            labels: [for (final f in c.chatFilters) _filterLabel(context, f)],
            selected: c.chatFilters.indexOf(c.chatFilter).clamp(0, 99),
            onSelected: (i) => c.setChatFilter(c.chatFilters[i]),
          ),
        ),
      if (c.scope == ExploreScope.posts && networked) ?_order(context),
    ];
    final body = <Widget>[
      for (final s in sections) ..._section(context, s, slots, q),
    ];
    final empty = body.isEmpty;
    out.addAll(body);
    if (empty && busy) out.add(const RowSkeleton());
    if (waiting) {
      out.add(
        Padding(
          padding: EdgeInsets.only(top: empty && !_all ? 8 : 12),
          child: SearchNetworksRow(
            query: q,
            search: net!,
            dependencies: widget.dependencies,
          ),
        ),
      );
    }
    if (failed.isNotEmpty) {
      out.add(
        FindFailures(
          failed: failed.values.toList(),
          onRetry: (l) => l.forEach(net!.retry),
        ),
      );
    }
    if (empty && !busy && !waiting && failed.isEmpty) out.add(_nothing(context, q));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: out,
    );
  }

  Widget _nothing(BuildContext context, String q) {
    String t(String en, String fa) => inlineText(context, en, fa);
    if (c.failed) {
      return NothingHere(
        icon: AppIcons.warning,
        title: t('Search is unavailable right now', 'جستجو فعلاً در دسترس نیست'),
        below: Center(
          child: RowButton(
            label: t('Try again', 'دوباره'),
            onPressed: () => unawaited(c.reload()),
          ),
        ),
      );
    }
    final tab = exploreScopeLabel(context, c.scope);
    if (q.isEmpty) {
      return NothingHere(
        icon: AppIcons.search,
        title: t('Search in $tab', 'جستجو در $tab'),
        text: t(
          'Type a name or a few words.',
          'یک نام یا چند کلمه بنویسید.',
        ),
      );
    }
    final where = _all ? const <ExploreScope>[] : _elsewhere();
    final quoted = isolated(q);
    return NothingHere(
      icon: AppIcons.search,
      title: _all
          ? t('No results for “$quoted”', 'نتیجه‌ای برای «$quoted» نیست')
          : t('Nothing in $tab', 'در $tab چیزی نبود'),
      text: where.isEmpty
          ? t(
              'Check the spelling, or try fewer words.',
              'املای آن را ببینید یا کلمه‌های کمتری بنویسید.',
            )
          : t(
              'Other tabs have results for “$quoted”:',
              'برای «$quoted» در زبانه‌های دیگر نتیجه هست:',
            ),
      below: where.isEmpty
          ? null
          : ListCard(
              inset: 48,
              children: [
                for (final s in where)
                  AppRow(
                    minHeight: 56,
                    leading: IconTile(_iconOf(s), size: 36),
                    title: exploreScopeLabel(context, s),
                    end: const RowArrow(),
                    onTap: () => c.setScope(s),
                  ),
              ],
            ),
    );
  }

  static IconData _iconOf(ExploreScope s) => switch (s) {
    ExploreScope.chats => AppIcons.chat,
    ExploreScope.people => AppIcons.person,
    ExploreScope.channels => AppIcons.megaphone,
    ExploreScope.posts => AppIcons.feed,
    _ => AppIcons.miniApps,
  };

  static String _filterLabel(BuildContext context, String f) => switch (f) {
    ExploreSearchController.allChats => inlineText(context, 'All', 'همه'),
    FindKinds.messages => inlineText(context, 'Messages', 'پیام‌ها'),
    _ => mediaKindLabel(context, f),
  };

  /// Latest or top, when a network has both.
  Widget? _order(BuildContext context) {
    const orders = ['latest', 'top'];
    final offered = {
      for (final s in net!.sourcesOf(net!.kinds))
        for (final o in s.offers)
          if (o.kind == FindKinds.posts) ...o.sorts,
    };
    if (!orders.every(offered.contains)) return null;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: ChoiceChips(
        labels: [
          inlineText(context, 'Latest', 'تازه‌ترین'),
          inlineText(context, 'Top', 'برترین‌ها'),
        ],
        selected: net!.sort == 'top' ? 1 : 0,
        onSelected: (i) => net!.setSort(orders[i]),
      ),
    );
  }

  List<Widget> _section(
    BuildContext context,
    _Section s,
    List<FindSlot> slots,
    String q,
  ) {
    final mine = [
      for (final x in slots)
        if (s.kinds.contains(x.offer.kind)) x,
    ];
    final offers = [
      for (final x in mine)
        if (x.offer.quota &&
            !x.asked &&
            x.quota != null &&
            x.state == FindState.done)
          x,
    ];
    final recent = _all || q.isEmpty
        ? const <String>{}
        : {
            for (final x in mine)
              if (x.offer.recent && x.state == FindState.done)
                networkOf(x.source),
          };
    final note = recent.isEmpty ? null : RecentNote(networks: recent);
    if (s.answers.isEmpty && offers.isEmpty) return [?note];

    final limit = _all ? _brief : (_shown[s.title] ?? (c.scope == ExploreScope.people ? 20 : _page));
    final shown = s.answers.take(limit).toList();
    final more = s.answers.length > limit;
    final paged = mine.any((x) => x.next.isNotEmpty);
    final grid =
        s.kinds.contains(FindKinds.media) &&
        const {'photo', 'video', 'gif'}.contains(net!.media);
    return [
      SectionTitle(
        s.title,
        more: inlineText(context, 'More', 'بیشتر'),
        onMore: _all && more && s.tab != null ? () => c.setScope(s.tab!) : null,
      ),
      for (final x in offers)
        QuotaCard(slot: x, onSpend: (stars) => net!.spend(x, stars: stars)),
      if (grid && s.answers.isNotEmpty)
        FoundMediaGrid(
          hits: s.answers.cast(),
          search: net!,
          onOpen: (f) => unawaited(_open(f)),
        )
      else if (shown.isNotEmpty)
        ListCard(children: [for (final a in shown) _row(context, a, q)]),
      if (!_all && ((more && !grid) || paged))
        ShowMore(
          busy: mine.any((x) => x.loadingMore),
          onTap: () {
            setState(() => _shown[s.title] = limit + 20);
            if (grid || s.answers.length < limit + 20) mine.forEach(net!.more);
          },
        ),
      ?note,
    ];
  }

  Widget _row(BuildContext context, _Answer a, String q) => switch (a) {
    FoundAt() => FoundRow(
      key: ValueKey(_idOf(a)),
      found: a,
      actions: _actions,
      query: q,
      brief: _all || a.hit.kind == FindKinds.messages,
      busy: _opening == _idOf(a),
      onTap: () => unawaited(_open(a)),
    ),
    KeptMessage() => _KeptRow(kept: a, actions: _actions, query: q),
    _ => _HitRow(
      hit: a as ExploreHit,
      query: q,
      dependencies: widget.dependencies,
      controller: c,
      onOpenSpace: widget.onOpenSpace,
    ),
  };
}

class _Section {
  const _Section(this.title, this.answers, {this.tab, this.kinds = const []});
  final String title;
  final List<_Answer> answers;

  /// The tab that has all of them.
  final ExploreScope? tab;

  /// What its messengers' answers are of, for their next pages and allowances.
  final List<String> kinds;
}

/// The way to ask Buddy the same words.
class _AskRow extends StatelessWidget {
  const _AskRow({required this.query, required this.onAsk});
  final String query;
  final ValueChanged<String> onAsk;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Material(
        color: p.ask,
        borderRadius: BorderRadius.circular(AppShape.control),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const ValueKey('explore-ask-row'),
          onTap: () => onAsk(query),
          child: SizedBox(
            height: AppMetrics.field,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14),
              child: Row(
                children: [
                  Icon(AppIcons.spark, size: 20, color: p.onSoft),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      inlineText(
                        context,
                        'Ask Buddy: “${isolated(query)}”',
                        'از بادی بپرسید: «${isolated(query)}»',
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.body,
                        fontWeight: FontWeight.w600,
                        color: p.onSoft,
                      ),
                    ),
                  ),
                  Icon(AppIcons.chevronForward, size: 16, color: p.onSoft),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Sends the words to the messengers. Until this, or Search on the keyboard,
/// they stay on the device.
class SearchNetworksRow extends StatelessWidget {
  const SearchNetworksRow({
    required this.query,
    required this.search,
    required this.dependencies,
  });
  final String query;
  final NetworkSearch search;
  final AppDependencies dependencies;

  @override
  Widget build(BuildContext context) {
    final on = [
      for (final s in search.sourcesOf(search.kinds))
        if (search.isOn(s)) s,
    ];
    return ListCard(
      children: [
        AppRow(
          key: const ValueKey('explore-search-networks'),
          leading: const IconTile(AppIcons.search),
          title: inlineText(
            context,
            'Search your messengers for “${isolated(query)}”',
            'جستجوی «${isolated(query)}» در پیام‌رسان‌ها',
          ),
          subtitle: Text(
            on.isEmpty
                ? inlineText(
                    context,
                    'None is chosen. Tap to choose.',
                    'هیچ‌کدام انتخاب نشده. برای انتخاب بزنید.',
                  )
                : sourcesLine(context, on),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: AppRow.subtitleStyle(context),
          ),
          end: const RowArrow(),
          onTap: on.isEmpty
              ? () => unawaited(
                  showAppSheet<void>(
                    context,
                    SourcesSheet(search: search, dependencies: dependencies),
                  ),
                )
              : search.submit,
        ),
      ],
    );
  }
}

/// A message this device keeps. Finding it sent nothing anywhere.
class _KeptRow extends StatelessWidget {
  const _KeptRow({
    required this.kept,
    required this.actions,
    required this.query,
  });
  final KeptMessage kept;
  final FoundActions actions;
  final String query;

  @override
  Widget build(BuildContext context) {
    final repo = actions.search.repo;
    final chat = repo.chat(kept.chatId);
    if (chat == null) return const SizedBox.shrink();
    final m = kept.message;
    final by = m.sender.me
        ? inlineText(context, 'You', 'شما')
        : (chat.kind == 'dm' ? '' : m.sender.name);
    final text = m.body.isEmpty
        ? (m.media?.name ?? '')
        : m.body.replaceAll(RegExp(r'\s*\n\s*'), ' ');
    return AppRow(
      onTap: () => unawaited(actions.openKept(context, kept)),
      leading: RowAvatar(
        name: chat.title,
        url: chat.avatar.isEmpty ? null : repo.api.mediaUrlNow(chat.avatar),
        network: chat.platform,
      ),
      title: chat.title,
      titleDirection: textDirectionOf(chat.title),
      titleSpan: markedSpan(context, chat.title, query),
      subtitle: SizedBox(
        width: double.infinity,
        child: markedText(
          context,
          by.isEmpty ? text : '$by: $text',
          query,
          maxLines: 1,
          style: AppRow.subtitleStyle(context),
        ),
      ),
      time: foundWhen(context, m.ts),
    );
  }
}

/// One of Buddy's own answers.
class _HitRow extends StatefulWidget {
  const _HitRow({
    required this.hit,
    required this.query,
    required this.dependencies,
    required this.controller,
    this.onOpenSpace,
  });

  final ExploreHit hit;
  final String query;
  final AppDependencies dependencies;
  final ExploreSearchController controller;
  final ValueChanged<String>? onOpenSpace;

  @override
  State<_HitRow> createState() => _HitRowState();
}

class _HitRowState extends State<_HitRow> {
  ExploreHit get hit => widget.hit;
  AppDependencies get dependencies => widget.dependencies;
  ExploreSearchController get controller => widget.controller;
  bool _acting = false;

  MarketListing? get _listing =>
      hit.payload is MarketListing ? hit.payload as MarketListing : null;

  bool get _installed =>
      _listing != null && controller.installedBotIds.contains(_listing!.botId);

  bool get _suggested => switch (hit.payload) {
    {'task': {'status': 'suggested'}} => true,
    _ => false,
  };

  Future<void> _entity(String section) => entry.showExploreEntity(
    context,
    dependencies,
    section: section,
    title: hit.title,
    id: hit.id,
  );

  Future<void> _open() async {
    final p = hit.payload;
    switch (hit.kind) {
      case HitKind.chats:
        if (p is ChatSummary) await AppRoutes.current.openChat(context, dependencies, p);
      case HitKind.posts:
        if (p is SocialPost) {
          await entry.showExplorePost(context, dependencies, p);
        }
      case HitKind.people:
        await _entity('Users');
      case HitKind.spaces:
        final open = widget.onOpenSpace;
        if (p is Map && p['member'] != false && open != null) {
          open(hit.title);
        } else {
          await _entity('Spaces');
        }
      case HitKind.agents:
        await _entity('Agents');
      case HitKind.apps:
        await _entity('Apps');
      case HitKind.themes:
        await _act();
      case HitKind.tasks:
        await showTasksPanel(context, dependencies);
        await controller.today.load();
    }
  }

  /// What the row's button does.
  Future<void> _act() async {
    if (_acting) return;
    setState(() => _acting = true);
    try {
      final listing = _listing;
      switch (hit.kind) {
        case HitKind.agents || HitKind.apps when listing != null:
          if (await store.addListing(context, dependencies, listing)) {
            controller.markInstalled(listing.botId);
          }
        case HitKind.themes when listing != null:
          await store.applyListingTheme(context, dependencies, listing);
        case HitKind.tasks:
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
        default:
          break;
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  String? _action(BuildContext context) => switch (hit.kind) {
    HitKind.agents || HitKind.apps when !_installed => inlineText(
      context,
      'Get',
      'دریافت',
    ),
    HitKind.themes => inlineText(context, 'Apply', 'اعمال'),
    HitKind.tasks when _suggested => context.l10n.start,
    _ => null,
  };

  Widget _leading() {
    const size = AppMetrics.avatar;
    final hit = this.hit;
    final payload = hit.payload;
    return switch (hit.kind) {
      HitKind.agents || HitKind.apps => BotAvatar.fromFields(
        id: hit.id.isEmpty ? hit.title : hit.id,
        name: hit.title,
        kind: hit.kind == HitKind.apps ? 'tool' : 'agent',
        avatar: hit.avatar,
        radius: size / 2,
      ),
      HitKind.tasks => const IconTile(AppIcons.check, warning: true),
      HitKind.themes => const IconTile(AppIcons.palette),
      HitKind.chats when payload is ChatSummary => WithNetwork(
        network: payload.network,
        child: ChatAvatar(chat: payload, radius: size / 2),
      ),
      _ => AvatarPicture(
        avatar: hit.avatar,
        size: size,
        fallback: LetterTile(hit.title),
      ),
    };
  }

  @override
  Widget build(BuildContext context) {
    final action = _action(context);
    final chat = hit.payload is ChatSummary
        ? hit.payload! as ChatSummary
        : null;
    return AppRow(
      onTap: () => unawaited(_open()),
      leading: _leading(),
      title: hit.title,
      titleDirection: textDirectionOf(hit.title),
      titleSpan: hit.kind == HitKind.posts
          ? null
          : markedSpan(context, hit.title, widget.query),
      subtitle: hit.subtitle.isEmpty
          ? null
          : SizedBox(
              width: double.infinity,
              child: hit.kind == HitKind.posts
                  ? markedText(
                      context,
                      hit.subtitle,
                      widget.query,
                      maxLines: 1,
                      style: AppRow.subtitleStyle(context),
                    )
                  : Text(
                      hit.subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textDirection: textDirectionOf(hit.subtitle),
                      textAlign: Directionality.of(context) == TextDirection.rtl
                          ? TextAlign.right
                          : TextAlign.left,
                      style: AppRow.subtitleStyle(context),
                    ),
            ),
      time: hit.at == null
          ? ''
          : foundWhen(context, hit.at!.millisecondsSinceEpoch),
      count: chat?.unread ?? 0,
      end: action == null
          ? null
          : RowButton(
              label: action,
              busy: _acting,
              onPressed: () => unawaited(_act()),
            ),
    );
  }
}
