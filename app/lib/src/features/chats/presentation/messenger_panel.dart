import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/chats.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/repositories/messengers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/action_list.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/messenger.dart' show BridgedChat;
import '../../../domain/models/messenger_find.dart' show Places;
import '../../../domain/models/space.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/widgets/create_workspace.dart';
import '../../messengers/data/place_reads.dart';
import '../../messengers/presentation/bridged_summary.dart';
import '../../messengers/presentation/connected_messengers_page.dart' show MessengersPanel;
import '../../messengers/presentation/groups/new_group_page.dart';
import '../../messengers/presentation/network_badges.dart';
import '../../messengers/presentation/network_mark.dart';
import '../../messengers/presentation/new_messenger_chat.dart';
import '../../messengers/presentation/stories/stories_row.dart';
import 'chat_list_entries.dart';
import 'chat_list_tiles.dart';
import 'messenger_chrome.dart';
import 'new_chat_page.dart';
import 'requests.dart';

part 'messenger_panel/actions.dart';
part 'messenger_panel/filtering.dart';
part 'messenger_panel/loading.dart';
part 'messenger_panel/rows.dart';
part 'messenger_panel/state.dart';

/// Every conversation of the account in one place, like a messenger: direct
/// chats with people and agents, and one row per project. A project's rooms
/// stay folded under that row until it is expanded. A row leads to the address
/// of its chat, or of its room in its space.
///
/// With [dense] chrome and rows shrink for a narrow desktop rail — not for
/// the full-width mobile chats tab.
class MessengerPanel extends StatelessWidget {
  const MessengerPanel({super.key, this.dense = false, this.topContentInset = 0, this.bell, this.tab = '', this.onTab});

  /// The tab the address names: a [ChatFilter] by its name, for the chats of
  /// one messenger with the messenger after it (`messengers/telegram`), "" for
  /// all of them. Null where the address says nothing of the list, which stays
  /// as it was left then.
  final String? tab;

  /// The person went to another tab.
  final ValueChanged<String>? onTab;

  /// Narrow desktop rail sizing; leave false on the mobile chats tab.
  final bool dense;

  /// Extra top padding inside the scroll (home floating app bar). Content
  /// starts clear of the bar and scrolls under it — same pattern as Explore.
  final double topContentInset;

  /// The way to the notifications, among the buttons of the title.
  final Widget? bell;

  @override
  Widget build(BuildContext context) => ScaffoldMessenger(
    child: _ChatList(dense: dense, topContentInset: topContentInset, bell: bell, tab: tab, onTab: onTab),
  );
}

class _ChatList extends ConsumerStatefulWidget {
  const _ChatList({this.dense = false, this.topContentInset = 0, this.bell, this.tab, this.onTab});

  /// See [MessengerPanel.tab] and [MessengerPanel.onTab].
  final String? tab;
  final ValueChanged<String>? onTab;

  /// See [MessengerPanel.bell].
  final Widget? bell;

  /// Compact chrome for a desktop side rail.
  final bool dense;

  /// See [MessengerPanel.topContentInset].
  final double topContentInset;

  @override
  ConsumerState<_ChatList> createState() => _ChatListState();
}

class _ChatListState extends _ChatListBase with _ChatListLoading, _ChatListActions, _ChatListFiltering, _ChatListRows {
  @override
  void initState() {
    super.initState();
    _ask(widget.tab);
    final repo = _messengers = ref.read(messengersProvider);
    if (repo != null) {
      _lastRepoSig = _repoSig();
      repo.addListener(_messengersChanged);
      // Counted before init so the repository starts the live feed as soon as it knows there is a gateway.
      _liveRetained = true;
      repo.retainLive();
      unawaited(repo.init());
    }
  }

  @override
  void didUpdateWidget(_ChatList old) {
    super.didUpdateWidget(old);
    if (widget.tab != old.tab) _ask(widget.tab);
  }

  @override
  void dispose() {
    _repoTimer?.cancel();
    _queryTimer?.cancel();
    _messengers?.removeListener(_messengersChanged);
    if (_liveRetained) _messengers?.releaseLive();
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dense = widget.dense;
    final gutter = dense ? 12.0 : context.metrics.gutter;
    final chats = ref.watch(chatsProvider);
    final requests = ref.watch(requestsProvider).value?.length ?? 0;
    final d = _d;
    final shown = d.shown;
    // Phone chats tab: header, search, filters, and rows share one scroll.
    // Beside a chat (the desktop split) the header and search stay put and only the list scrolls.
    final size = MediaQuery.sizeOf(context);
    final beside = size.width >= 720 && !AppHeightClass.fromHeight(size.height).isCompact;
    final pageScroll = !dense && !beside;
    final top = context.metrics.barTop + widget.topContentInset;
    // Phone chats tab: clear the floating tab pill.
    final listBottom = pageScroll ? 90 + MediaQuery.viewPaddingOf(context).bottom : 24.0;
    // A brand new account: nothing to list, so the messengers to connect take the place of the list,
    // and the search, badges and filter tabs (which have nothing to work on) go.
    final repo = ref.watch(messengersProvider);
    final connectHome =
        !dense &&
        !chats.loading &&
        chats.error == null &&
        d.noChatItems &&
        !d.hasMessengers &&
        _query.isEmpty &&
        repo != null &&
        repo.available == true &&
        ref.watch(messengerApiProvider) != null;
    final connectPanel = connectHome
        ? KeyedSubtree(
            key: const ValueKey('connect-home'),
            child: MessengersPanel(
              repo: repo,
              api: ref.watch(messengerApiProvider)!,
              agents: ref.watch(agentApiProvider),
            ),
          )
        : null;
    final waiting = chats.loading || chats.error != null || shown.isEmpty;
    final filters = _filters;
    // They lead the list, and go when the person looks for something in it. A narrow rail has no room for them.
    final stories = dense || connectHome || _query.isNotEmpty ? null : const StoriesRow();
    final chrome = MessengerChrome(
      title: context.l10n.chats,
      search: _search,
      onSearchChanged: _searchChanged,
      onClearSearch: () => setState(() {
        _search.clear();
        _query = '';
      }),
      filterIndex: math.max(0, filters.indexOf(_filter)),
      onFilter: (i) => _pick(filters[i.clamp(0, filters.length - 1)]),
      filterNames: [for (final f in filters) _filterName(context, f)],
      // Only what is new in all of them: how many chats there are says nothing.
      filterCounts: [for (final f in filters) f == ChatFilter.all ? d.unreadAll : 0],
      bell: widget.bell,
      // Where only the list scrolls they are part of it, so that they leave the room to the chats.
      stories: pageScroll ? stories : null,
      onCompose: _composeMenu,
      bare: connectHome,
      onConnect: connectHome ? null : () => unawaited(AppRoutes.current.open(context, AppPaths.messengers)),
      requests: requests,
      onRequests: requests == 0 ? null : () => unawaited(AppRoutes.current.open(context, AppPaths.requests)),
    );
    final networks = connectHome ? null : _networkFilter();
    final syncNotice = _syncNotice();

    if (pageScroll) {
      final list = SliverListCard(
        itemCount: shown.length,
        itemBuilder: (context, i) => _rowFor(shown[i], dense, grouped: true),
      );
      return Scaffold(
        // Host glass ([GlassSurface] / sheet / floating panel) paints the fill;
        // an opaque scaffold would hide the frost.
        backgroundColor: Colors.transparent,
        body: RefreshIndicator(
          onRefresh: _refresh,
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverPadding(
                padding: EdgeInsets.fromLTRB(gutter, top, gutter, listBottom),
                sliver: SliverMainAxisGroup(
                  slivers: [
                    SliverToBoxAdapter(child: chrome),
                    if (syncNotice != null) SliverToBoxAdapter(child: syncNotice),
                    if (networks != null) SliverToBoxAdapter(child: networks),
                    SliverToBoxAdapter(child: SizedBox(height: context.space(8))),
                    if (connectPanel != null)
                      SliverToBoxAdapter(child: connectPanel)
                    else if (waiting)
                      SliverToBoxAdapter(child: _listPlaceholder(shown, expand: false))
                    else
                      list,
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      // Host glass ([GlassSurface] / sheet / floating panel) paints the fill;
      // an opaque scaffold would hide the frost.
      backgroundColor: Colors.transparent,
      body: ScrollEdges(
        inset: EdgeInsets.fromLTRB(gutter, top, gutter, 0),
        top: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [chrome, ?syncNotice, ?networks]),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: gutter),
          child: connectPanel != null
              ? SingleChildScrollView(
                  padding: EdgeInsets.only(bottom: listBottom),
                  child: connectPanel,
                )
              : waiting
              ? _listPlaceholder(shown, expand: true)
              : RefreshIndicator(
                  onRefresh: _refresh,
                  // The app's own design has one card for the rows, here too.
                  child: !dense
                      ? CustomScrollView(
                          physics: const AlwaysScrollableScrollPhysics(),
                          slivers: [
                            if (stories != null) SliverToBoxAdapter(child: stories),
                            SliverPadding(
                              padding: EdgeInsets.only(bottom: listBottom),
                              sliver: SliverListCard(
                                itemCount: shown.length,
                                itemBuilder: (context, i) => _rowFor(shown[i], dense, grouped: true),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: EdgeInsets.only(bottom: listBottom),
                          itemCount: shown.length,
                          itemBuilder: (context, i) => _rowFor(shown[i], dense),
                        ),
                ),
        ),
      ),
    );
  }
}
