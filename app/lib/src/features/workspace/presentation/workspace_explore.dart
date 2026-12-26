import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/post.dart';
import '../../../domain/models/uploaded_file.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/navigation/app_routes.dart';
import 'profile/entity_profile.dart';
import 'workspace_search_cards.dart';
import '../../../design/theme/shapes.dart';
import 'workspace_search_model.dart';

/// The Explore panel's key: where its search, sections and results are (for
/// tests and anything that needs to tell it from the page under it).
const exploreKey = ValueKey('explore');

/// Opens Explore from the feed: a search across Buddy with no space scope,
/// so it has no "in this space" tab. [onOpenSpace] opens a space the user is
/// a member of by name.
Future<void> showExplore(
  BuildContext context,
  AppDependencies dependencies, {
  String query = '',
  ValueChanged<String>? onOpenSpace,
}) => showFloatingPanel(
  context,
  SearchPanel(
    key: exploreKey,
    workspace: '',
    dependencies: dependencies,
    feed: true,
    initialQuery: query,
    onOpenSpace: onOpenSpace,
  ),
  maxWidth: 920,
  barrierLabel: context.l10n.closeExplore,
);

class SearchPanel extends StatefulWidget {
  const SearchPanel({
    super.key,
    required this.workspace,
    this.spaceId = '',
    this.dependencies,
    this.feed = false,
    this.initialQuery = '',
    this.onOpenSpace,
  });
  final String workspace;
  final String spaceId;
  final AppDependencies? dependencies;

  /// Opened from the feed, outside any space: only the platform-wide
  /// sections, without the space/explore tab bar.
  final bool feed;
  final String initialQuery;
  final ValueChanged<String>? onOpenSpace;
  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  int localSection = 0;
  int globalSection = 0;
  late String query = widget.initialQuery;
  late final searchField = TextEditingController(text: widget.initialQuery);
  static const local = [
    'Users',
    'Agents',
    'Apps',
    'Media',
    'Documents',
    'Links',
    'GIFs',
    'Messages',
  ];
  static const global = ['Users', 'Agents', 'Apps', 'Posts', 'Workspaces'];

  /// What the feed's search covers: people, the user's and public spaces,
  /// the posts of their Following feed, their direct chats and the market's
  /// agents and apps.
  static const feedSections = [
    'Users',
    'Spaces',
    'Posts',
    'Chats',
    'Agents',
    'Apps',
  ];
  @override
  void initState() {
    super.initState();
    tabs = TabController(length: 2, vsync: this, initialIndex: 0)
      ..addListener(() {
        if (!tabs.indexIsChanging) setState(() {});
      });
  }

  @override
  void dispose() {
    searchField.dispose();
    tabs.dispose();
    super.dispose();
  }

  /// Whether the results are the space's own (the first tab inside a space).
  bool get _local => !widget.feed && tabs.index == 0;

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 600;
    final sections = widget.feed
        ? feedSections
        : _local
        ? local
        : global;
    final selected = _local ? localSection : globalSection;
    return Padding(
      padding: context.insets(EdgeInsets.fromLTRB(
        compact ? 14 : 24,
        18,
        compact ? 14 : 24,
        12,
      )),
      child: Column(
        children: [
          Row(
            children: [
              Icon(AppIcons.search, size: context.iconSize(30)),
              SizedBox(width: context.space(12)),
              Expanded(
                child: Text(
                  widget.feed
                      ? context.l10n.explore
                      : compact
                      ? context.l10n.discover
                      : context.l10n.searchDiscover,
                  style: TextStyle(
                    fontSize: context.text.title,
                    fontWeight: context.weight(700),
                  ),
                ),
              ),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close),
              ),
            ],
          ),
          SizedBox(height: context.space(18)),
          TextField(
            controller: searchField,
            autofocus: true,
            onChanged: (value) => setState(() => query = value),
            decoration: InputDecoration(
              prefixIcon: const Icon(AppIcons.search),
              hintText: _local
                  ? context.l10n.search3(widget.workspace)
                  : context.l10n.searchAllOfBuddy,
            ),
          ),
          SizedBox(height: context.space(9)),
          _SearchSectionNav(
            sections: sections,
            selected: selected,
            onSelect: (value) => setState(() {
              if (_local) {
                localSection = value;
              } else {
                globalSection = value;
              }
            }),
          ),
          Expanded(
            child: AnimatedSwitcher(
              duration: context.motion(240),
              child: _SearchResults(
                key: ValueKey('${tabs.index}-$selected-$query'),
                section: sections[selected],
                global: !_local,
                feed: widget.feed,
                workspace: widget.workspace,
                spaceId: widget.spaceId,
                query: query,
                onOpenSpace: widget.onOpenSpace,
                dependencies: widget.dependencies,
              ),
            ),
          ),
          // Outside a space there is nothing to scope the search to.
          if (!widget.feed) ...[
            SizedBox(height: context.space(9)),
            SegmentedTabBar(
              controller: tabs,
              compact: compact,
              labels: [context.l10n.inLabel(widget.workspace), context.l10n.exploreBuddy],
              icons: const [AppIcons.hub, AppIcons.search],
            ),
          ],
        ],
      ),
    );
  }
}

class _SearchSectionNav extends StatelessWidget {
  const _SearchSectionNav({
    required this.sections,
    required this.selected,
    required this.onSelect,
  });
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

class _SearchResults extends StatefulWidget {
  const _SearchResults({
    super.key,
    required this.section,
    required this.global,
    this.feed = false,
    required this.workspace,
    required this.spaceId,
    required this.query,
    this.onOpenSpace,
    this.dependencies,
  });
  final String section;
  final bool global;
  final bool feed;
  final ValueChanged<String>? onOpenSpace;
  final String workspace;
  final String spaceId;
  final String query;
  final AppDependencies? dependencies;
  @override
  State<_SearchResults> createState() => _SearchResultsState();
}

/// Scope + paginated search results. The in-workspace tab searches only the
/// current space (members, installed agents/tools, space files/messages) while
/// the Explore tab searches the whole platform, loading more on scroll.
class _SearchResultsState extends State<_SearchResults> {
  final ScrollController _scroll = ScrollController();
  late WorkspaceSearchModel _found = _search();

  WorkspaceSearchModel _search() => WorkspaceSearchModel(
    service: widget.dependencies?.service,
    section: widget.section,
    global: widget.global,
    feed: widget.feed,
    spaceId: widget.spaceId,
    query: widget.query,
  )..load();

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
  }

  @override
  void didUpdateWidget(covariant _SearchResults old) {
    super.didUpdateWidget(old);
    if (old.query != widget.query ||
        old.section != widget.section ||
        old.global != widget.global ||
        old.spaceId != widget.spaceId) {
      _found.dispose();
      _found = _search();
    }
  }

  @override
  void dispose() {
    _scroll.dispose();
    _found.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scroll.hasClients || _scroll.position.extentAfter > 300) return;
    unawaited(_found.loadMore());
  }

  /// Opens a result: a chat, a post, a space the user is in, or a profile.
  VoidCallback? _opener(SearchHit hit) {
    final deps = widget.dependencies;
    final payload = hit.payload;
    if (payload is ChatSummary && deps != null) {
      return () => AppRoutes.current.openChat(context, deps, payload);
    }
    if (payload is SocialPost) {
      return () => showFloatingPanel(
        context,
        PostPreview(post: payload, dependencies: deps),
        maxWidth: 640,
        maxHeight: 700,
        barrierLabel: context.l10n.closePost,
      );
    }
    if (widget.section == 'Spaces' &&
        payload is Map &&
        payload['member'] != false &&
        widget.onOpenSpace != null) {
      return () {
        Navigator.of(context).pop();
        widget.onOpenSpace!(hit.title);
      };
    }
    if (const [
      'Users',
      'Agents',
      'Apps',
      'Workspaces',
      'Spaces',
      'Rooms',
    ].contains(widget.section)) {
      return () => openEntityProfile(
        context,
        deps,
        section: widget.section,
        title: hit.title,
        id: hit.id,
        spaceId: widget.spaceId,
      );
    }
    return null;
  }

  static String _feedScope(String section) => switch (section) {
    'Spaces' => appL10n.yourSpacesAndPublicSpaces,
    'Posts' => appL10n.postsOfThePeopleYouFollow,
    'Chats' => appL10n.yourDirectChatsByWhoThey,
    'Agents' || 'Apps' => appL10n.fromTheMarket,
    _ => appL10n.discoverAcrossThePlatform,
  };

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _found,
    builder: (context, _) => _results(context),
  );

  Widget _results(BuildContext context) {
    final section = widget.section, items = _found.items;
    final count = _found.loading ? null : items.length;
    final deps = widget.dependencies;
    // The results that are rows (not posts or files) share one card.
    final rows = items
        .where((h) => h.payload is! SocialPost && h.payload is! UploadedFile)
        .toList();
    return Column(
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(2, 14, 2, 10)),
          child: Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: ShapeDecoration(
                  color: context.surfaceColor(SurfaceRole.inset),
                  shape: context.style.shapeOf(context.corners(12)),
                ),
                child: Icon(sectionIcon(section), size: context.iconSize(19)),
              ),
              SizedBox(width: context.space(10)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      context.l10n.data(section),
                      style: TextStyle(
                        fontSize: context.text.heading,
                        fontWeight: context.weight(700),
                      ),
                    ),
                    Text(
                      widget.feed
                          ? _feedScope(section)
                          : widget.global
                          ? context.l10n.discoverAcrossThePlatform
                          : context.l10n.resultsFromWorkspace(widget.workspace),
                      style: TextStyle(fontSize: context.text.small),
                    ),
                  ],
                ),
              ),
              if (count != null)
                Chip(
                  avatar: Icon(AppIcons.spark, size: context.iconSize(13)),
                  label: Text(
                    context.l10n.countFound(count),
                    style: TextStyle(fontSize: context.text.small),
                  ),
                ),
            ],
          ),
        ),
        Expanded(
          child: Builder(
            builder: (context) {
              if (_found.loading) return const SkeletonList();
              if (items.isEmpty) {
                return PanelEmpty(
                  icon: AppIcons.searchX,
                  title: context.l10n.noMatchingResults,
                  message: context.l10n.tryAnotherQueryOrClearFilters,
                );
              }
              return ListView.builder(
                controller: _scroll,
                padding: context.insets(const EdgeInsets.only(bottom: 12)),
                itemCount: items.length + (_found.more ? 1 : 0),
                itemBuilder: (context, index) {
                  if (index >= items.length) {
                    return const SkeletonListTile();
                  }
                  final hit = items[index];
                  final payload = hit.payload;
                  // A post shows in full, as the feed shows it.
                  if (payload is SocialPost && deps != null) {
                    return SearchPostCard(
                      key: ValueKey('post-${payload.id}'),
                      post: payload,
                      dependencies: deps,
                    );
                  }
                  // A file shows as its own card: a player, a picture, a link
                  // or a document.
                  if (payload is UploadedFile && deps != null) {
                    return Padding(
                      padding: context.insets(const EdgeInsets.only(bottom: 10)),
                      child: SearchMediaCard(
                        file: payload,
                        service: deps.service,
                      ),
                    );
                  }
                  // People, agents, apps, spaces and messages sit together on
                  // one card, a row each.
                  final first = identical(rows.first, hit);
                  final last = identical(rows.last, hit);
                  final r = Radius.circular(AppShape.innerOf(context) - 2);
                  return Container(
                    margin: context.insets(EdgeInsets.only(bottom: last ? 10 : 0)),
                    padding: context.insets(EdgeInsets.fromLTRB(
                      8,
                      first ? 8 : 0,
                      8,
                      last ? 8 : 0,
                    )),
                    decoration: ShapeDecoration(
                      color: context.surfaceColor(SurfaceRole.card),
                      shape: context.style.shapeOf(BorderRadius.vertical(
                        top: first ? r : Radius.zero,
                        bottom: last ? r : Radius.zero,
                      )),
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
                      dependencies: widget.dependencies,
                    ),
                  );
                },
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Opens what an inline Explore result names: a person, agent, app or space
/// profile. [section] is one of Users, Agents, Apps, Spaces.
Future<void> showExploreEntity(
  BuildContext context,
  AppDependencies dependencies, {
  required String section,
  required String title,
  String id = '',
}) => openEntityProfile(
  context,
  dependencies,
  section: section,
  title: title,
  id: id,
);

/// Opens a post found by an inline Explore search.
Future<void> showExplorePost(
  BuildContext context,
  AppDependencies dependencies,
  SocialPost post,
) => showFloatingPanel(
  context,
  PostPreview(post: post, dependencies: dependencies),
  maxWidth: 640,
  maxHeight: 700,
  barrierLabel: context.l10n.closePost,
);
