import 'dart:async';

import 'package:flutter/material.dart';

import '../../../app_dependencies.dart';
import '../../../core/formatting/billing_units.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/theme/theme_roles.dart';
import '../../../core/theme/theme_surface.dart';
import '../../../data/models/bot.dart';
import '../../../data/models/space.dart';
import '../../../shared/widgets/design/line_icon.dart';
import '../../../shared/widgets/design/page_parts.dart';
import '../../../shared/widgets/page_app_bar.dart';
import '../../agents/presentation/agents_screen.dart';
import '../../explore/explore_text.dart';
import '../../explore/network/found_sheets.dart' show isolated, shortCount;
import '../../../shared/widgets/app_form.dart';
import '../../../shared/widgets/app_inputs.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../../shared/widgets/panel_empty.dart';
import '../../../shared/widgets/segmented_tab_bar.dart';
import '../../../shared/widgets/skeleton.dart';
import '../../../shared/widgets/sky_ui.dart';

/// The tabs of the Store page.
enum MarketTab { all, agents, apps, bots }

/// Agents and apps: what others published, to add to a space, and the bots of
/// the person's own. Publishing one of those, or making a new one, is behind
/// the plus.
class MarketScreen extends StatefulWidget {
  const MarketScreen({
    super.key,
    required this.dependencies,
    this.tab = MarketTab.all,
  });

  final AppDependencies dependencies;

  /// The tab it opens on.
  final MarketTab tab;

  @override
  State<MarketScreen> createState() => _MarketScreenState();
}

/// Pagination state for one kind. Agents and apps page independently: one can
/// run out while the other still has more.
class _Feed {
  _Feed(this.type);
  final String type;
  List<MarketListing> items = [];
  bool hasMore = false;
  bool loadingMore = false;
  bool loadMoreFailed = false;
}

class _MarketScreenState extends State<MarketScreen> {
  static const _pageSize = 20;

  /// How many of a kind stand on the first tab.
  static const _few = 5;
  final _agents = _Feed('agent');
  final _apps = _Feed('tool');
  final search = TextEditingController();
  final _scroll = ScrollController();
  final _mineKey = GlobalKey<AgentsScreenState>();
  late MarketTab _tab = widget.tab;
  Timer? _typing;
  List<Bot> _mine = const [];
  bool _loading = true;
  String? _error;
  String _query = '';

  /// The category picked under a tab; null is all of them.
  String? _category;

  /// Bumped on every fresh load so late "load more" responses for a previous
  /// query or refresh are discarded instead of being appended.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    _load();
    _loadMine();
  }

  @override
  void dispose() {
    _typing?.cancel();
    _scroll.dispose();
    search.dispose();
    super.dispose();
  }

  Future<List<MarketListing>> _fetch(String type, String query, int offset) =>
      widget.dependencies.service.fetchMarket(
        type: type,
        query: query,
        limit: _pageSize,
        offset: offset,
      );

  Future<void> _loadMine() async {
    try {
      final bots = await widget.dependencies.service.fetchBots();
      if (mounted) setState(() => _mine = AgentsScreen.shownOf(bots));
    } catch (_) {
      // The Store stands without them; the Bots tab says what went wrong.
    }
  }

  Future<void> _load() async {
    _typing?.cancel();
    final generation = ++_generation;
    setState(() {
      _loading = true;
      _error = null;
    });
    final query = search.text.trim();
    try {
      final results = await Future.wait([
        _fetch(_agents.type, query, 0),
        _fetch(_apps.type, query, 0),
      ]);
      if (!mounted || generation != _generation) return;
      setState(() {
        for (final (feed, page) in [
          (_agents, results[0]),
          (_apps, results[1]),
        ]) {
          feed.items = _dedupe(page);
          feed.hasMore = page.length >= _pageSize;
          feed.loadingMore = false;
          feed.loadMoreFailed = false;
        }
        _query = query;
        _loading = false;
      });
    } catch (e) {
      if (!mounted || generation != _generation) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _typed(String text) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      if (mounted && search.text.trim() != _query) _load();
    });
  }

  Future<void> _loadMore(_Feed feed) async {
    if (_loading || feed.loadingMore || !feed.hasMore) return;
    final generation = _generation;
    setState(() {
      feed.loadingMore = true;
      feed.loadMoreFailed = false;
    });
    try {
      final page = await _fetch(feed.type, _query, feed.items.length);
      if (!mounted || generation != _generation) return;
      final known = {for (final item in feed.items) item.id};
      final fresh = _dedupe(page).where((item) => known.add(item.id)).toList();
      setState(() {
        feed.items = [...feed.items, ...fresh];
        // Stop when the server has nothing new, so a backend that ignores
        // `offset` can never make the list repeat itself forever.
        feed.hasMore = fresh.isNotEmpty && page.length >= _pageSize;
        feed.loadingMore = false;
      });
    } catch (_) {
      if (!mounted || generation != _generation) return;
      setState(() {
        feed.loadingMore = false;
        feed.loadMoreFailed = true;
      });
    }
  }

  static List<MarketListing> _dedupe(List<MarketListing> items) {
    final seen = <String>{};
    return [
      for (final item in items)
        if (seen.add(item.id)) item,
    ];
  }

  _Feed? get _feed => switch (_tab) {
    MarketTab.agents => _agents,
    MarketTab.apps => _apps,
    _ => null,
  };

  /// A short page (or a category) can leave the list too short to scroll, so
  /// no scroll would ever ask for the next one.
  void _fill() {
    final feed = _feed;
    if (!mounted || feed == null || !_scroll.hasClients) return;
    if (!feed.loadMoreFailed && _scroll.position.extentAfter < 250) {
      _loadMore(feed);
    }
  }

  void _pick(MarketTab tab) {
    setState(() {
      _tab = tab;
      _category = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  Future<void> _publish() async {
    final published = await showAppForm<bool>(
      context,
      _PublishDialog(dependencies: widget.dependencies),
    );
    if (published == true) await _load();
  }

  Future<void> _add(String what) async {
    if (what == 'publish') return _publish();
    if (_tab != MarketTab.bots) {
      _pick(MarketTab.bots);
      await WidgetsBinding.instance.endOfFrame;
    }
    await _mineKey.currentState?.create(what);
    await _loadMine();
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(
          exploreText(context, 'Agents & apps', 'عامل‌ها و برنامه‌ها'),
        ),
        actions: [
          Builder(
            builder: (context) => RoundAction(
              icon: LineIcons.plus,
              tooltip: l.create,
              primary: true,
              onPressed: () async {
                final picked = await showButtonMenu<String>(context, [
                  menuItem('agent', LineIcons.bot, exploreText(context, 'New agent', 'عامل تازه')),
                  menuItem('tool', LineIcons.miniApps, exploreText(context, 'New app', 'برنامه‌ی تازه')),
                  menuItem('publish', LineIcons.megaphone, l.publish),
                ]);
                if (picked != null && mounted) await _add(picked);
              },
            ),
          ),
        ],
      ),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: AppMetrics.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SoftSearchField(
                  controller: search,
                  hintText: exploreText(
                    context,
                    'Search agents and apps',
                    'جستجوی عامل‌ها و برنامه‌ها',
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  onSubmitted: (_) => _load(),
                  trailing: search.text.isEmpty
                      ? null
                      : RoundAction(
                          icon: LineIcons.close,
                          iconSize: 20,
                          tooltip: l.clear,
                          onPressed: () {
                            search.clear();
                            _load();
                          },
                        ),
                ),
                const SizedBox(height: 4),
                SegmentedTabBar(
                  labels: [
                    l.all,
                    l.agents,
                    l.apps,
                    exploreText(context, 'Bots', 'ربات‌ها'),
                  ],
                  selectedIndex: _tab.index,
                  onTap: (i) => _pick(MarketTab.values[i]),
                ),
              ],
            ),
          ),
          Expanded(child: _body(context)),
        ],
      ),
    );
  }

  Widget _body(BuildContext context) {
    final l = context.l10n;
    final padding = EdgeInsets.fromLTRB(
      AppMetrics.gutter,
      0,
      AppMetrics.gutter,
      24 + MediaQuery.viewPaddingOf(context).bottom,
    );
    if (_tab == MarketTab.bots) {
      return AgentsScreen(
        key: _mineKey,
        dependencies: widget.dependencies,
        query: search.text.trim(),
        padding: padding,
        onChanged: _loadMine,
      );
    }
    if (_loading) {
      return ListView(
        padding: padding.copyWith(top: 12),
        children: [for (var i = 0; i < 7; i++) const SkeletonListTile()],
      );
    }
    if (_error != null) {
      return ListView(
        padding: padding,
        children: [
          NothingHere(
            icon: LineIcons.warning,
            title: exploreText(
              context,
              'The Store did not load',
              'فروشگاه بارگیری نشد',
            ),
            text: _error!,
            below: Center(
              child: RowButton(label: l.tryAgain, onPressed: _load),
            ),
          ),
        ],
      );
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _fill());
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        // Only this list may page; the chips scroll sideways and also bubble
        // up here.
        if (n.metrics.axis == Axis.vertical &&
            n is! ScrollMetricsNotification) {
          _fill();
        }
        return false;
      },
      child: RefreshIndicator(
        onRefresh: () => Future.wait([_load(), _loadMine()]),
        child: ListView(
          controller: _scroll,
          physics: const AlwaysScrollableScrollPhysics(),
          padding: padding,
          children: _feed == null ? _everything() : _one(_feed!),
        ),
      ),
    );
  }

  Widget _listings(Iterable<MarketListing> items) => ListCard(
    children: [
      for (final item in items)
        _ListingRow(
          listing: item,
          onGet: () =>
              addMarketListingToSpace(context, widget.dependencies, item),
        ),
    ],
  );

  /// The first tab: some of each, and the person's own.
  List<Widget> _everything() {
    final l = context.l10n;
    final more = exploreText(context, 'More', 'بیشتر');
    final words = _query.toLowerCase();
    final mine = [
      for (final b in _mine)
        if (words.isEmpty || b.name.toLowerCase().contains(words)) b,
    ];
    final parts = <Widget>[];
    if (words.isEmpty) {
      // An agent, an app, an agent: neither kind buries the other.
      final mixed = <MarketListing>[
        for (var i = 0; i < _few; i++) ...[
          ..._agents.items.skip(i).take(1),
          ..._apps.items.skip(i).take(1),
        ],
      ].take(_few);
      if (mixed.isNotEmpty) {
        parts
          ..add(SectionTitle(exploreText(context, 'Recommended', 'پیشنهادی')))
          ..add(_listings(mixed));
      }
    } else {
      for (final (feed, tab, name) in [
        (_agents, MarketTab.agents, l.agents),
        (_apps, MarketTab.apps, l.apps),
      ]) {
        if (feed.items.isEmpty) continue;
        parts
          ..add(
            SectionTitle(
              name,
              more: more,
              onMore: feed.items.length > _few ? () => _pick(tab) : null,
            ),
          )
          ..add(_listings(feed.items.take(_few)));
      }
    }
    if (mine.isNotEmpty) {
      parts
        ..add(
          SectionTitle(
            exploreText(context, 'Installed', 'نصب شده'),
            more: more,
            onMore: mine.length > _few ? () => _pick(MarketTab.bots) : null,
          ),
        )
        ..add(
          ListCard(
            children: [
              for (final b in mine.take(_few))
                AppRow(
                  leading: BotAvatar(bot: b, radius: AppMetrics.avatar / 2),
                  title: b.name,
                  titleDirection: scriptDirectionOf(b.name),
                  subtitle: Text(
                    botLine(b),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.subtitleStyle(context),
                  ),
                  end: const RowArrow(),
                  onTap: () => _pick(MarketTab.bots),
                ),
            ],
          ),
        );
    }
    return parts.isEmpty ? [_nothing(null)] : parts;
  }

  /// Everything of one kind, a page at a time.
  List<Widget> _one(_Feed feed) {
    final categories = {
      for (final item in feed.items)
        if (item.category.trim().isNotEmpty) item.category.trim(),
    }.toList()..sort();
    final category = categories.contains(_category) ? _category : null;
    final shown = [
      for (final item in feed.items)
        if (category == null || item.category.trim() == category) item,
    ];
    return [
      if (categories.length > 1)
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: ChoiceChips(
            labels: [
              context.l10n.all,
              for (final c in categories) context.l10n.dataLoose(c),
            ],
            selected: category == null ? 0 : categories.indexOf(category) + 1,
            onSelected: (i) =>
                setState(() => _category = i == 0 ? null : categories[i - 1]),
          ),
        ),
      SizedBox(height: categories.length > 1 ? 4 : 8),
      if (shown.isEmpty) _nothing(feed) else _listings(shown),
      if (feed.loadMoreFailed)
        Center(
          child: Padding(
            padding: const EdgeInsets.only(top: 12),
            child: RowButton(
              label: context.l10n.couldnTLoadMoreTapTo,
              onPressed: () => _loadMore(feed),
            ),
          ),
        )
      else if (feed.hasMore)
        const Padding(
          padding: EdgeInsets.only(top: 8),
          child: SkeletonListTile(),
        ),
    ];
  }

  Widget _nothing(_Feed? feed) => _query.isNotEmpty
      ? NothingHere(
          icon: LineIcons.search,
          title: exploreText(context, 'Nothing found', 'چیزی پیدا نشد'),
        )
      : NothingHere(
          icon: feed == _apps ? LineIcons.miniApps : LineIcons.bot,
          title: context.l10n.nothingPublishedHereYet,
          text: feed == _apps
              ? context.l10n.appsAppearHereWhenCreatorsPublish
              : context.l10n.browseAgentsThenAddOneTo,
        );
}

/// Something published: a tap tells all about it, Get adds it to a space.
class _ListingRow extends StatelessWidget {
  const _ListingRow({required this.listing, required this.onGet});

  final MarketListing listing;
  final VoidCallback onGet;

  String _kind(BuildContext context) => context.l10n.data(listing.kindLabel);

  String _installs(BuildContext context) => exploreText(
    context,
    '${shortCount(context, listing.installs)} ${listing.installs == 1 ? 'install' : 'installs'}',
    '${shortCount(context, listing.installs)} نصب',
  );

  /// Its kind, what it costs if it does, and how many have it (what it is
  /// about, while nobody has).
  String _line(BuildContext context) => [
    _kind(context),
    if (listing.price > 0) _priceLabel(context, listing),
    if (listing.installs > 0)
      _installs(context)
    else if (listing.description.isNotEmpty)
      isolated(listing.description)
    else if (listing.category.isNotEmpty)
      context.l10n.dataLoose(listing.category),
  ].join(' · ');

  void _showAll(BuildContext context) => showAppSheet<void>(
    context,
    Builder(
      builder: (sheet) => Padding(
        padding: const EdgeInsets.fromLTRB(
          AppMetrics.gutter,
          4,
          AppMetrics.gutter,
          16,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                _ListingArt(listing: listing, radius: 32),
                const SizedBox(width: 8),
                Expanded(
                  child: SheetTitle(
                    listing.name,
                    text: [
                      _kind(context),
                      if (listing.category.isNotEmpty)
                        context.l10n.dataLoose(listing.category),
                      _priceLabel(context, listing),
                      if (listing.installs > 0) _installs(context),
                    ].join(' · '),
                  ),
                ),
              ],
            ),
            if (listing.description.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 12, 4, 4),
                child: AutoDirection(
                  text: listing.description,
                  child: Text(listing.description),
                ),
              ),
            const SizedBox(height: 16),
            WideButton(
              label: context.l10n.addToASpace,
              icon: LineIcons.plus,
              onPressed: () {
                Navigator.of(sheet).pop();
                onGet();
              },
            ),
          ],
        ),
      ),
    ),
    fullScreen: false,
  );

  @override
  Widget build(BuildContext context) => AppRow(
    leading: _ListingArt(listing: listing, radius: AppMetrics.avatar / 2),
    title: listing.name,
    titleDirection: scriptDirectionOf(listing.name),
    subtitle: Text(
      _line(context),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: AppRow.subtitleStyle(context),
    ),
    end: RowButton(
      label: exploreText(context, 'Get', 'دریافت'),
      onPressed: onGet,
    ),
    onTap: () => _showAll(context),
  );
}

class _ListingArt extends StatelessWidget {
  const _ListingArt({required this.listing, required this.radius});

  final MarketListing listing;
  final double radius;

  @override
  Widget build(BuildContext context) {
    return BotAvatar(
      bot:
          listing.bot ??
          Bot(
            id: listing.botId,
            ownerId: listing.publisherId,
            accountId: '',
            name: listing.name,
            kind: listing.isApp ? 'tool' : 'agent',
            vmType: '',
            status: '',
            avatar: listing.avatar,
          ),
      radius: radius,
    );
  }
}

String _priceLabel(BuildContext context, MarketListing listing) =>
    listing.price == 0
    ? context.l10n.free
    : localDigits(context, formatLedgerCredits(listing.price));

/// A workspace or a direct-chat space the caller can add a listing into.
class _SpaceChoice {
  const _SpaceChoice({
    required this.id,
    required this.title,
    required this.direct,
  });

  final String id;
  final String title;
  final bool direct;
}

class _AddToDialog extends StatefulWidget {
  const _AddToDialog({required this.dependencies, required this.listingName});

  final AppDependencies dependencies;
  final String listingName;

  @override
  State<_AddToDialog> createState() => _AddToDialogState();
}

class _AddToDialogState extends State<_AddToDialog> {
  List<_SpaceChoice> _workspaces = const [];
  List<_SpaceChoice> _directs = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        widget.dependencies.service.fetchSpaces(),
        widget.dependencies.service.fetchChats(),
      ]);
      if (!mounted) return;
      final spaces = results[0] as List<Workspace>;
      final chats = results[1] as List<ChatSummary>;
      final seenDirect = <String>{};
      setState(() {
        _workspaces = [
          for (final space in spaces)
            if (space.id.isNotEmpty && space.spaceKind != 'direct')
              _SpaceChoice(
                id: space.id,
                title: space.name.isEmpty ? context.l10n.workspace : space.name,
                direct: false,
              ),
        ];
        _directs = [
          for (final chat in chats)
            if (chat.direct &&
                chat.spaceId.isNotEmpty &&
                seenDirect.add(chat.spaceId))
              _SpaceChoice(id: chat.spaceId, title: chat.title, direct: true),
        ];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(20, 16, 8, 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    context.l10n.addToASpace,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w800,
                      letterSpacing: -.3,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: context.l10n.close,
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close_rounded),
                ),
              ],
            ),
            Padding(
              padding: const EdgeInsetsDirectional.only(end: 12),
              child: Text(
                context.l10n.chooseWhereShouldLiveAWorkspace(widget.listingName),
                style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Expanded(child: _body(scheme)),
          ],
        ),
      ),
    );
  }

  Widget _body(ColorScheme scheme) {
    if (_loading) {
      return const SkeletonList(itemCount: 4);
    }
    if (_error != null) {
      return PanelEmpty(
        icon: Icons.error_outline_rounded,
        title: context.l10n.couldNotLoadSpaces,
        message: _error!,
      );
    }
    if (_workspaces.isEmpty && _directs.isEmpty) {
      return PanelEmpty(
        icon: Icons.workspaces_outlined,
        title: context.l10n.noSpacesYet,
        message:
            context.l10n.createAWorkspaceOrOpenA,
      );
    }
    return ListView(
      children: [
        if (_workspaces.isNotEmpty) ...[
          SectionTitle(context.l10n.workspaces),
          const SizedBox(height: 4),
          for (final space in _workspaces) _choiceTile(space, scheme),
        ],
        if (_directs.isNotEmpty) ...[
          if (_workspaces.isNotEmpty) const SizedBox(height: 12),
          SectionTitle(context.l10n.directChats),
          const SizedBox(height: 4),
          for (final chat in _directs) _choiceTile(chat, scheme),
        ],
      ],
    );
  }

  Widget _choiceTile(_SpaceChoice choice, ColorScheme scheme) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Icon(
        choice.direct ? Icons.forum_rounded : Icons.workspaces_rounded,
        color: scheme.primary,
      ),
      title: Text(
        choice.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(choice.direct ? context.l10n.directChat : context.l10n.workspace),
      onTap: () => Navigator.pop(context, choice),
    );
  }
}

/// Dialog that lets the user publish one of their bots to the marketplace.
class _PublishDialog extends StatefulWidget {
  const _PublishDialog({required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<_PublishDialog> createState() => _PublishDialogState();
}

class _PublishDialogState extends State<_PublishDialog> {
  List<Bot> _bots = [];
  bool _loading = true;
  String _type = 'agent';
  Bot? _selected;
  final nameController = TextEditingController();
  final descController = TextEditingController();
  double _price = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    nameController.dispose();
    descController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final bots = await widget.dependencies.service.fetchBots();
      setState(() {
        _bots = bots;
        final agents = bots.where((b) => b.kind == _type);
        _selected = agents.isNotEmpty
            ? agents.first
            : bots.isEmpty
            ? null
            : bots.first;
        if (_selected?.isTool ?? false) _type = 'tool';
        _loading = false;
      });
    } catch (_) {
      setState(() => _loading = false);
    }
  }

  Future<void> _submit() async {
    final bot = _selected;
    if (bot == null) return;
    final price = creditsToLedger(_price);
    try {
      await widget.dependencies.service.publishListing(
        botId: bot.id,
        type: _type,
        name: nameController.text.trim().isEmpty
            ? bot.name
            : nameController.text.trim(),
        description: descController.text.trim(),
        price: price,
      );
      if (mounted) Navigator.pop(context, true);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.publishFailed(e))));
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final shown = _bots.where((b) => b.kind == _type).toList();
    return AppFormFrame(
      icon: Icons.storefront_outlined,
      title: context.l10n.publishToTheMarket,
      subtitle: context.l10n.pickOneOfYourBotsAnd,
      submit: context.l10n.publish,
      onSubmit: _loading || _selected == null ? null : _submit,
      children: [
        if (_loading)
          const SkeletonField()
        else if (_bots.isEmpty)
          Text(
            context.l10n.youHaveNoBotsYetCreate,
            style: TextStyle(color: scheme.onSurfaceVariant),
          )
        else ...[
          AppSegmentedField<String>(
            label: context.l10n.type,
            value: _type,
            onChanged: (v) => setState(() {
              _type = v;
              final match = _bots.where((b) => b.kind == v);
              _selected = match.isEmpty ? null : match.first;
            }),
            choices: [
              AppChoice('agent', context.l10n.agent, icon: Icons.smart_toy_outlined),
              AppChoice('tool', context.l10n.app, icon: Icons.apps_outlined),
            ],
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              AppFieldLabel(context.l10n.bot),
              if (shown.isEmpty)
                Text(
                  _type == 'agent'
                      ? context.l10n.youHaveNoAgentsYet
                      : context.l10n.youHaveNoAppsYet,
                  style: TextStyle(color: scheme.onSurfaceVariant),
                ),
              for (final b in shown)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Material(
                    color: _selected?.id == b.id
                        ? ThemeRoles.selectedFill(context)
                        : context.surfaceColor(SurfaceRole.card),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(
                        AppShape.controlOf(context),
                      ),
                      side: _selected?.id == b.id
                          ? BorderSide(
                              color: scheme.primary.withValues(alpha: .35),
                            )
                          : context.surfaceEdge(SurfaceRole.card),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: ListTile(
                      onTap: () => setState(() => _selected = b),
                      leading: BotAvatar(
                        bot: b,
                        radius: 20,
                      ),
                      title: Text(
                        b.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: Text('${b.kindLabel} · ${b.status}'),
                      trailing: _selected?.id == b.id
                          ? Icon(
                              Icons.check_circle_rounded,
                              color: scheme.primary,
                            )
                          : null,
                    ),
                  ),
                ),
            ],
          ),
          TextField(
            controller: nameController,
            decoration: InputDecoration(
              labelText: context.l10n.listingTitle,
              hintText: _selected?.name,
              helperText: context.l10n.leaveEmptyToUseTheBot,
            ),
          ),
          TextField(
            controller: descController,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
              labelText: context.l10n.description,
              alignLabelWithHint: true,
            ),
          ),
          AppAmountField(
            label: context.l10n.price,
            hint: _price == 0
                ? context.l10n.freeToAddUsageIsStill2
                : '≈ ${formatLedgerUsd(creditsToLedger(_price))}',
            value: _price,
            max: 5000,
            step: 10,
            decimals: 0,
            unit: 'credits',
            presets: const [0, 50, 100, 500, 1000],
            presetLabel: (v) => v == 0 ? context.l10n.free : compactDecimal(v),
            format: (v) => v == 0 ? context.l10n.free : '${compactDecimal(v)} ${appL10n.data('credits')}',
            onChanged: (v) => setState(() => _price = v),
          ),
        ],
      ],
    );
  }
}


/// Asks where to put [listing] (a workspace or a direct chat) and installs
/// it there. Shared by the Store's Discover tab and Explore's "Get" buttons.
/// Returns whether it was added.
Future<bool> addMarketListingToSpace(
  BuildContext context,
  AppDependencies dependencies,
  MarketListing listing,
) async {
  final choice = await showAdaptivePanel<_SpaceChoice>(
    context,
    _AddToDialog(dependencies: dependencies, listingName: listing.name),
    maxWidth: 440,
    maxHeight: 560,
  );
  if (choice == null || !context.mounted) return false;
  final messenger = ScaffoldMessenger.of(context);
  final l10n = context.l10n;
  try {
    await dependencies.service.installListing(listing.id, spaceId: choice.id);
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.addedTo(listing.name, choice.title))),
    );
    return true;
  } catch (e) {
    messenger.showSnackBar(
      SnackBar(content: Text(l10n.couldNotAdd2(listing.name, e))),
    );
    return false;
  }
}
