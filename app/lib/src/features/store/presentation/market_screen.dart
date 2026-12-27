import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../data/paged.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../agents/presentation/agents_screen.dart';
import '../data/market_feed.dart';
import 'market_dialogs.dart';
import 'market_listing_row.dart';

// The rest of what opens with this part of the app, which loads when it is
// first needed.
export 'market_dialogs.dart';

/// The tabs of the Store page.
enum MarketTab { all, agents, apps, bots }

/// Agents and apps: what others published, to add to a space, and the bots of
/// the person's own. Publishing one of those, or making a new one, is behind
/// the plus.
class MarketScreen extends ConsumerStatefulWidget {
  const MarketScreen({
    super.key,
    this.tab = MarketTab.all,
  });

  /// The tab it opens on.
  final MarketTab tab;

  @override
  ConsumerState<MarketScreen> createState() => _MarketScreenState();
}

typedef _Feed = AsyncNotifierProvider<MarketFeed, Paged<MarketListing>>;

class _MarketScreenState extends ConsumerState<MarketScreen> {
  /// How many of a kind stand on the first tab.
  static const _few = 5;
  final search = TextEditingController();
  final _scroll = ScrollController();
  final _mineKey = GlobalKey<AgentsScreenState>();
  late MarketTab _tab = widget.tab;
  Timer? _typing;
  String _query = '';

  /// The category picked under a tab; null is all of them.
  String? _category;

  @override
  void dispose() {
    _typing?.cancel();
    _scroll.dispose();
    search.dispose();
    super.dispose();
  }

  _Feed get _agents =>
      marketFeedProvider((type: 'agent', query: _query));

  _Feed get _apps =>
      marketFeedProvider((type: 'tool', query: _query));

  List<MarketListing> _items(_Feed feed) =>
      ref.watch(feed).value?.items ?? const [];

  /// Looks for the words of the field now.
  void _look() {
    _typing?.cancel();
    setState(() => _query = search.text.trim());
  }

  /// Reads both lists again.
  Future<void> _refresh() async {
    ref
      ..invalidate(_agents)
      ..invalidate(_apps);
    try {
      await (ref.read(_agents.future), ref.read(_apps.future)).wait;
    } catch (_) {
      // The page says it.
    }
  }

  void _typed(String text) {
    setState(() {});
    _typing?.cancel();
    _typing = Timer(const Duration(milliseconds: 350), () {
      if (mounted) _look();
    });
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
    if (ref.read(feed).value?.moreError == null &&
        _scroll.position.extentAfter < 250) {
      ref.read(feed.notifier).more();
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
      const PublishDialog(),
    );
    if (published == true) await _refresh();
  }

  Future<void> _add(String what) async {
    if (what == 'publish') return _publish();
    if (_tab != MarketTab.bots) {
      _pick(MarketTab.bots);
      await WidgetsBinding.instance.endOfFrame;
    }
    await _mineKey.currentState?.create(what);
  }

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(
          inlineText(context, 'Agents & apps', 'عامل‌ها و برنامه‌ها'),
        ),
        actions: [
          Builder(
            builder: (context) => RoundAction(
              icon: AppIcons.plus,
              tooltip: l.create,
              primary: true,
              onPressed: () async {
                final picked = await showButtonMenu<String>(context, [
                  menuItem('agent', AppIcons.bot, inlineText(context, 'New agent', 'عامل تازه')),
                  menuItem('tool', AppIcons.miniApps, inlineText(context, 'New app', 'برنامه‌ی تازه')),
                  menuItem('publish', AppIcons.megaphone, l.publish),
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
            padding: EdgeInsets.symmetric(horizontal: context.metrics.gutter),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SoftSearchField(
                  controller: search,
                  hintText: inlineText(
                    context,
                    'Search agents and apps',
                    'جستجوی عامل‌ها و برنامه‌ها',
                  ),
                  textInputAction: TextInputAction.search,
                  onChanged: _typed,
                  onSubmitted: (_) => _look(),
                  trailing: search.text.isEmpty
                      ? null
                      : RoundAction(
                          icon: AppIcons.close,
                          iconSize: 20,
                          tooltip: l.clear,
                          onPressed: () {
                            search.clear();
                            _look();
                          },
                        ),
                ),
                SizedBox(height: context.space(4)),
                SegmentedTabBar(
                  labels: [
                    l.all,
                    l.agents,
                    l.apps,
                    inlineText(context, 'Bots', 'ربات‌ها'),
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
      context.metrics.gutter,
      0,
      context.metrics.gutter,
      context.space(24) + MediaQuery.viewPaddingOf(context).bottom,
    );
    if (_tab == MarketTab.bots) {
      return AgentsScreen(
        key: _mineKey,
        query: search.text.trim(),
        padding: padding,
      );
    }
    final (agents, apps) = (ref.watch(_agents), ref.watch(_apps));
    final error = agents.error ?? apps.error;
    if (error == null && !(agents.hasValue && apps.hasValue)) {
      return ListView(
        padding: padding.copyWith(top: 12),
        children: [for (var i = 0; i < 7; i++) const SkeletonListTile()],
      );
    }
    if (!(agents.hasValue && apps.hasValue)) {
      return ListView(
        padding: padding,
        children: [
          NothingHere(
            icon: AppIcons.warning,
            title: inlineText(
              context,
              'The Store did not load',
              'فروشگاه بارگیری نشد',
            ),
            text: '$error',
            below: Center(
              child: RowButton(label: l.tryAgain, onPressed: _refresh),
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
        onRefresh: () => Future.wait([
          _refresh(),
          ref.read(myBotsProvider.notifier).refresh(),
        ]),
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
        ListingRow(
          listing: item,
          onGet: () =>
              addMarketListingToSpace(context, item),
        ),
    ],
  );

  /// The first tab: some of each, and the person's own.
  List<Widget> _everything() {
    final l = context.l10n;
    final more = inlineText(context, 'More', 'بیشتر');
    final words = _query.toLowerCase();
    final mine = [
      for (final b in AgentsScreen.shownOf(
        ref.watch(myBotsProvider).value ?? const [],
      ))
        if (words.isEmpty || b.name.toLowerCase().contains(words)) b,
    ];
    final parts = <Widget>[];
    if (words.isEmpty) {
      // An agent, an app, an agent: neither kind buries the other.
      final mixed = <MarketListing>[
        for (var i = 0; i < _few; i++) ...[
          ..._items(_agents).skip(i).take(1),
          ..._items(_apps).skip(i).take(1),
        ],
      ].take(_few);
      if (mixed.isNotEmpty) {
        parts
          ..add(SectionTitle(inlineText(context, 'Recommended', 'پیشنهادی')))
          ..add(_listings(mixed));
      }
    } else {
      for (final (feed, tab, name) in [
        (_agents, MarketTab.agents, l.agents),
        (_apps, MarketTab.apps, l.apps),
      ]) {
        final items = _items(feed);
        if (items.isEmpty) continue;
        parts
          ..add(
            SectionTitle(
              name,
              more: more,
              onMore: items.length > _few ? () => _pick(tab) : null,
            ),
          )
          ..add(_listings(items.take(_few)));
      }
    }
    if (mine.isNotEmpty) {
      parts
        ..add(
          SectionTitle(
            inlineText(context, 'Installed', 'نصب شده'),
            more: more,
            onMore: mine.length > _few ? () => _pick(MarketTab.bots) : null,
          ),
        )
        ..add(
          ListCard(
            children: [
              for (final b in mine.take(_few))
                AppRow(
                  leading: BotAvatar(bot: b, size: context.metrics.avatar),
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
    return parts.isEmpty ? [_nothing()] : parts;
  }

  /// Everything of one kind, a page at a time.
  List<Widget> _one(_Feed feed) {
    final list = ref.watch(feed).requireValue;
    final categories = {
      for (final item in list.items)
        if (item.category.trim().isNotEmpty) item.category.trim(),
    }.toList()..sort();
    final category = categories.contains(_category) ? _category : null;
    final shown = [
      for (final item in list.items)
        if (category == null || item.category.trim() == category) item,
    ];
    return [
      if (categories.length > 1)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 4)),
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
      SizedBox(height: categories.length > 1 ? context.space(4) : context.space(8)),
      if (shown.isEmpty) _nothing(apps: _tab == MarketTab.apps) else _listings(shown),
      if (list.moreError != null)
        Center(
          child: Padding(
            padding: context.insets(const EdgeInsets.only(top: 12)),
            child: RowButton(
              label: context.l10n.couldnTLoadMoreTapTo,
              onPressed: () => ref.read(feed.notifier).more(),
            ),
          ),
        )
      else if (list.hasMore)
        Padding(
          padding: context.insets(const EdgeInsets.only(top: 8)),
          child: const SkeletonListTile(),
        ),
    ];
  }

  Widget _nothing({bool apps = false}) => _query.isNotEmpty
      ? NothingHere(
          icon: AppIcons.search,
          title: inlineText(context, 'Nothing found', 'چیزی پیدا نشد'),
        )
      : NothingHere(
          icon: apps ? AppIcons.miniApps : AppIcons.bot,
          title: context.l10n.nothingPublishedHereYet,
          text: apps
              ? context.l10n.appsAppearHereWhenCreatorsPublish
              : context.l10n.browseAgentsThenAddOneTo,
        );
}

