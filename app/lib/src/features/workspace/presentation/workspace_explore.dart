import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/near_end.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sheet_body.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import 'workspace_search.dart';
import 'workspace_search_cards.dart';

/// The Explore panel's key: where its search, sections and results are (for
/// tests and anything that needs to tell it from the page under it).
const exploreKey = ValueKey('explore');

/// The search at an address: over the whole of Tooti, or over the space
/// [spaceId], called [name] where that is known.
class SearchPage extends ConsumerWidget {
  const SearchPage({super.key, this.query = '', this.spaceId = '', this.name = '', this.tab = '', this.onAsked});
  final String query, spaceId, name;

  /// See [SearchPanel.tab] and [SearchPanel.onAsked].
  final String tab;
  final void Function(String query, String tab)? onAsked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (spaceId.isEmpty) {
      return SearchPanel(key: exploreKey, workspace: '', feed: true, initialQuery: query, tab: tab, onAsked: onAsked);
    }
    final space = name.isNotEmpty
        ? name
        : ref.watch(mySpacesProvider).value?.where((s) => s.id == spaceId).firstOrNull?.name ?? '';
    return SearchPanel(workspace: space, spaceId: spaceId, initialQuery: query, tab: tab, onAsked: onAsked);
  }
}

class SearchPanel extends StatefulWidget {
  const SearchPanel({
    super.key,
    required this.workspace,
    this.spaceId = '',
    this.feed = false,
    this.initialQuery = '',
    this.tab = '',
    this.onAsked,
  });
  final String workspace;
  final String spaceId;

  /// Opened from the feed, outside any space: only the platform-wide
  /// sections, without the space/explore tab bar.
  final bool feed;
  final String initialQuery;

  /// The section it is on, such as `users`; for the search over all of Tooti
  /// from inside a space with [everywhere] before it (`everywhere/users`). The
  /// first for any other word.
  final String tab;

  /// The person went to another section, or looks for other words.
  final void Function(String query, String tab)? onAsked;

  static const everywhere = 'everywhere';

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  int localSection = 0;
  int globalSection = 0;
  late String query = widget.initialQuery;
  late final searchField = TextEditingController(text: widget.initialQuery);
  static const local = ['Users', 'Agents', 'Apps', 'Media', 'Documents', 'Links', 'GIFs', 'Messages'];
  static const global = ['Users', 'Agents', 'Apps', 'Posts', 'Workspaces'];

  /// What the feed's search covers: people, the user's and public spaces,
  /// the posts of their Following feed, their direct chats and the market's
  /// agents and apps.
  static const feedSections = ['Users', 'Spaces', 'Posts', 'Chats', 'Agents', 'Apps'];
  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (tabs.indexIsChanging || _following) return;
        setState(() {});
        _say();
      });
    _show(widget.tab);
  }

  @override
  void didUpdateWidget(SearchPanel old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab && widget.tab != _tab) _show(widget.tab);
  }

  /// The address follows the words once the person pauses.
  Timer? _saying;

  /// The tabs turn because the address did.
  bool _following = false;

  void _show(String tab) {
    final parts = tab.split('/');
    final inside = !widget.feed && parts.first != SearchPanel.everywhere;
    final sections = widget.feed
        ? feedSections
        : inside
        ? local
        : global;
    final section = math.max(0, sections.indexWhere((s) => AppPaths.slug(s) == parts.last));
    inside ? localSection = section : globalSection = section;
    if (widget.feed) return;
    _following = true;
    tabs.index = inside ? 0 : 1;
    _following = false;
  }

  /// What the address calls the section that is open.
  String get _tab {
    final section = _local ? localSection : globalSection;
    final name = section == 0 ? '' : AppPaths.slug(_sections[section]);
    return widget.feed || _local ? name : [SearchPanel.everywhere, if (name.isNotEmpty) name].join('/');
  }

  void _say({bool now = true}) {
    _saying?.cancel();
    if (now) return widget.onAsked?.call(query.trim(), _tab);
    _saying = Timer(const Duration(milliseconds: 400), _say);
  }

  @override
  void dispose() {
    _saying?.cancel();
    searchField.dispose();
    tabs.dispose();
    super.dispose();
  }

  /// Whether the results are the space's own (the first tab inside a space).
  bool get _local => !widget.feed && tabs.index == 0;

  List<String> get _sections => widget.feed
      ? feedSections
      : _local
      ? local
      : global;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final sections = _sections;
    final selected = _local ? localSection : globalSection;
    // Outside a space there is nothing to scope the search to.
    final scope = widget.feed
        ? null
        : SegmentedTabBar(
            controller: tabs,
            compact: compact,
            labels: [context.l10n.inLabel(widget.workspace), context.l10n.exploreTooti],
            icons: const [AppIcons.hub, AppIcons.search],
          );
    final inSheet = AppSheetScope.inBottomSheetOf(context);
    return SheetBody(
      inset: context.insets(EdgeInsets.fromLTRB(compact ? 16 : 24, inSheet ? 4 : 18, compact ? 16 : 24, 12)),
      top: Column(
        children: [
          PanelHeader(
            title: widget.feed
                ? context.l10n.explore
                : compact
                ? context.l10n.discover
                : context.l10n.searchDiscover,
            onClose: inSheet ? null : () => Navigator.pop(context),
          ),
          SizedBox(height: context.space(12)),
          SoftSearchField(
            controller: searchField,
            autofocus: true,
            onChanged: (value) {
              setState(() => query = value);
              _say(now: false);
            },
            hintText: _local ? context.l10n.search3(widget.workspace) : context.l10n.searchAllOfTooti,
          ),
          SizedBox(height: context.space(9)),
          _SearchSectionNav(
            sections: sections,
            selected: selected,
            onSelect: (value) {
              setState(() => _local ? localSection = value : globalSection = value);
              _say();
            },
          ),
          if (inSheet) ?scope,
        ],
      ),
      body: AnimatedSwitcher(
        duration: context.motion(240),
        child: _SearchResults(
          key: ValueKey('${tabs.index}-$selected-$query'),
          section: sections[selected],
          global: !_local,
          feed: widget.feed,
          workspace: widget.workspace,
          spaceId: widget.spaceId,
          query: query,
        ),
      ),
      bottom: inSheet ? null : scope,
    );
  }
}

class _SearchSectionNav extends StatelessWidget {
  const _SearchSectionNav({required this.sections, required this.selected, required this.onSelect});
  final List<String> sections;
  final int selected;
  final ValueChanged<int> onSelect;
  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) => SegmentedTabBar(
      key: ValueKey(sections.join('-')),
      width: box.maxWidth,
      selectedIndex: selected,
      onTap: onSelect,
      labels: [for (final s in sections) context.l10n.data(s)],
      icons: [for (final section in sections) sectionIcon(section)],
    ),
  );
}

class _SearchResults extends ConsumerStatefulWidget {
  const _SearchResults({
    super.key,
    required this.section,
    required this.global,
    this.feed = false,
    required this.workspace,
    required this.spaceId,
    required this.query,
  });
  final String section;
  final bool global;
  final bool feed;
  final String workspace;
  final String spaceId;
  final String query;
  @override
  ConsumerState<_SearchResults> createState() => _SearchResultsState();
}

/// Scope + paginated search results. The in-workspace tab searches only the
/// current space (members, installed agents/tools, space files/messages) while
/// the Explore tab searches the whole platform, loading more on scroll.
class _SearchResultsState extends ConsumerState<_SearchResults> {
  SearchAsk get _ask =>
      (section: widget.section, global: widget.global, feed: widget.feed, spaceId: widget.spaceId, query: widget.query);

  /// Opens a result: a chat, a post, a space the user is in, or a profile.
  VoidCallback? _opener(SearchHit hit) {
    final payload = hit.payload;
    if (payload is ChatSummary) {
      return () => AppRoutes.current.openChat(context, payload);
    }
    if (payload is SocialPost) {
      return () => AppRoutes.current.open(context, AppPaths.post(payload.id), known: payload);
    }
    if (widget.section == 'Spaces' && payload is Map && payload['member'] != false) {
      return () => AppRoutes.current.openSpace(context, id: hit.id, name: hit.title);
    }
    if (const ['Users', 'Agents', 'Apps', 'Workspaces', 'Spaces', 'Rooms'].contains(widget.section)) {
      return () => AppRoutes.current.open(
        context,
        AppPaths.profile(section: widget.section, title: hit.title, id: hit.id, space: widget.spaceId),
        known: hit.title,
      );
    }
    return null;
  }

  static String _feedScope(String section) => switch (section) {
    'Spaces' => appL10n.yourSpacesAndPublicSpaces,
    'Posts' => appL10n.postsOfThePeopleYouFollow,
    'Chats' => appL10n.yourDirectChatsByWhoThey,
    'Agents' || 'Apps' => appL10n.fromTheMarket,
    _ => appL10n.data(section),
  };

  @override
  Widget build(BuildContext context) {
    final found = ref.watch(workspaceSearchProvider(_ask));
    final section = widget.section, items = found.items;
    final count = found.loading ? null : items.length;
    // The results that are rows (not posts or files) share one card.
    final rows = items.where((h) => h.payload is! SocialPost && h.payload is! UploadedFile).toList();
    if (found.loading) return const SkeletonList();
    if (items.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.searchX,
        title: context.l10n.noMatchingResults,
        message: context.l10n.tryAnotherQueryOrClearFilters,
      );
    }
    final name = Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
      child: Row(
        children: [
          Expanded(
            child: Text(
              widget.feed ? _feedScope(section) : context.l10n.data(section),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: SectionTitle.styleOf(context),
            ),
          ),
          if (count != null && count > 0) Text(localDigits(context, '$count'), style: AppRow.subtitleStyle(context)),
        ],
      ),
    );
    return NearEnd(
      onNear: () => unawaited(ref.read(workspaceSearchProvider(_ask).notifier).loadMore()),
      child: ListView.builder(
        padding: context.insets(const EdgeInsets.only(bottom: 12)),
        itemCount: 1 + items.length + (found.more ? 1 : 0),
        itemBuilder: (context, at) {
          if (at == 0) return name;
          final index = at - 1;
          if (index >= items.length) {
            return const SkeletonListTile();
          }
          final hit = items[index];
          final payload = hit.payload;
          // A post shows in full, as the feed shows it.
          if (payload is SocialPost) {
            return SearchPostCard(key: ValueKey('post-${payload.id}'), post: payload);
          }
          // A file shows as its own card: a player, a picture, a link
          // or a document.
          if (payload is UploadedFile) {
            return Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 10)),
              child: SearchMediaCard(file: payload),
            );
          }
          // People, agents, apps, spaces and messages sit together on
          // one card, a row each.
          final first = identical(rows.first, hit);
          final last = identical(rows.last, hit);
          final r = Radius.circular(AppShape.innerOf(context) - 2);
          return Container(
            margin: context.insets(EdgeInsets.only(bottom: last ? 10 : 0)),
            padding: context.insets(EdgeInsets.fromLTRB(8, first ? 8 : 0, 8, last ? 8 : 0)),
            decoration: ShapeDecoration(
              color: context.surfaceColor(SurfaceRole.card),
              shape: context.style.shapeOf(
                BorderRadius.vertical(top: first ? r : Radius.zero, bottom: last ? r : Radius.zero),
              ),
            ),
            child: SearchResultCard(
              section: section,
              title: hit.title,
              avatar: hit.avatar,
              subtitle: hit.subtitle,
              feed: widget.feed,
              spaceId: widget.spaceId,
              index: index,
              onOpen: widget.feed ? _opener(hit) : null,
            ),
          );
        },
      ),
    );
  }
}
