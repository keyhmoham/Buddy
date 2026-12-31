import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/messengers.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/layout/app_layout.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../shared/brand/app_brand.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/notifications_menu.dart';
import '../../assistant/presentation/today.dart';
import '../../explore/presentation/explore_landing.dart';
import '../../explore/presentation/explore_results.dart';
import '../../explore/presentation/explore_search.dart';
import '../../explore/presentation/explore_search_header.dart';
import 'followed_posts.dart';
import 'home_bar.dart';
import 'home_tab_bar.dart';

/// What Explore is asked for, as its address says it: the words, and the name
/// of the tab ("" is the first).
typedef ExploreAsk = ({String query, String tab, String only});

/// Explore: its field and tabs stay at the top, and what is new, or what was
/// found, scrolls under them.
class ExplorePage extends ConsumerStatefulWidget {
  const ExplorePage({
    super.key,
    required this.ask,
    required this.onAsked,
    required this.onAskAssistant,
    this.phone = false,
    this.shown = true,
    this.topInset = 0,
  });

  /// What the address asks for; null while it is the address of another place.
  final ExploreAsk? ask;

  /// The person asks for something else, which the address is to say.
  final ValueChanged<ExploreAsk> onAsked;

  /// Hands the words of the search to the assistant.
  final ValueChanged<String> onAskAssistant;

  /// It is a tab of a phone's home, with the tab bar over its end.
  final bool phone;

  /// It is the tab that shows.
  final bool shown;
  final double topInset;

  @override
  ConsumerState<ExplorePage> createState() => _ExplorePageState();
}

class _ExplorePageState extends ConsumerState<ExplorePage> {
  final _scroll = ScrollController();
  late final ExploreSearchController _search;

  /// What the address says, as this page asked for it or was asked.
  late ExploreAsk _addressed;

  /// The address follows the words once the person pauses.
  Timer? _asking;

  /// What was on the page when it last started at its top.
  String _searched = '';

  @override
  void initState() {
    super.initState();
    _search = ExploreSearchController(
      ref.read(tootiServiceProvider),
      messengers: ref.read(messengersProvider),
      today: () => ref.read(todayProvider).tasks,
    );
    _addressed = widget.ask ?? (query: '', tab: '', only: '');
    _search
      ..show(_addressed.query, _scopeOf(_addressed.tab), only: _addressed.only)
      ..addListener(_searchChanged);
    _searched = _searchOnPage;
  }

  @override
  void didUpdateWidget(ExplorePage old) {
    super.didUpdateWidget(old);
    final ask = widget.ask;
    if (ask == null || ask == _addressed) return;
    // Someone came by a link, or went back to what was asked before.
    _asking?.cancel();
    _addressed = ask;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _search.show(ask.query, _scopeOf(ask.tab), only: ask.only);
    });
  }

  @override
  void dispose() {
    _asking?.cancel();
    _search
      ..removeListener(_searchChanged)
      ..dispose();
    _scroll.dispose();
    super.dispose();
  }

  static ExploreScope _scopeOf(String tab) => ExploreScope.values.asNameMap()[tab] ?? ExploreScope.all;

  ExploreAsk get _asked => (
    query: _search.query.trim(),
    tab: _search.scope == ExploreScope.all ? '' : _search.scope.name,
    only: _search.chatFilter,
  );

  String get _searchOnPage => '${_search.query}\n${_search.scope}\n${_search.chatFilter}';

  void _searchChanged() {
    if (!mounted) return;
    if (_searchOnPage != _searched && _scroll.hasClients) _scroll.jumpTo(0);
    _searched = _searchOnPage;
    setState(() {});
    if (_asked == _addressed) return;
    _asking?.cancel();
    _asking = Timer(const Duration(milliseconds: 400), () {
      if (!mounted || _asked == _addressed || widget.ask == null) return;
      widget.onAsked(_addressed = _asked);
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _page(context);
    if (widget.phone) return page;
    final ownBar = themeSlotSurface(context, FeatureSlots.workspaceHeader) != null;
    return AppPane(
      child: Column(
        children: [
          if (ownBar) const HomeBar(anchored: true),
          Expanded(child: page),
        ],
      ),
    );
  }

  Widget _page(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final pad = AppLayout.columnMargin(context, box.maxWidth);
      return ScrollEdges(
        inset: EdgeInsets.fromLTRB(pad, widget.topInset + context.metrics.barTop, pad, 0),
        top: PlaceAccent(
          ColorProps.feed,
          child: ExploreSearchHeader(
            controller: _search,
            title: PageTop(
              title: context.l10n.explore,
              leading: const TootiLogo(),
              actions: const [NotificationsBell()],
            ),
          ),
        ),
        child: SingleChildScrollView(
          controller: _scroll,
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          padding: EdgeInsets.fromLTRB(pad, 0, pad, widget.phone ? 16 + HomeTabBar.occupied(context) : 32),
          child: _search.resting ? _landing(context) : _results(),
        ),
      );
    },
  );

  Widget _landing(BuildContext context) => ThemeSlotHost(
    slot: ThemeChromeSlots.feedAssistant,
    child: PlaceAccent(
      ColorProps.feed,
      child: ExploreLanding(
        search: _search,
        followed: FollowedPreview(
          onMore: () => unawaited(AppRoutes.current.open(context, AppPaths.following())),
          shown: widget.shown,
        ),
        shown: widget.shown,
      ),
    ),
  );

  Widget _results() => PlaceAccent(
    ColorProps.feed,
    child: ExploreResults(controller: _search, onAsk: widget.onAskAssistant),
  );
}
