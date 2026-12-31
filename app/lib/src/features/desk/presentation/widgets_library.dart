import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sheet_body.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/space.dart';
import '../../../shared/navigation/app_routes.dart';
import '../data/library_pins.dart';
import 'tool_avatar.dart';

/// The widgets and windows the person pinned: one tab per workspace, each a
/// grid of what is pinned on that space's desk.
class WidgetsLibrary extends ConsumerWidget {
  const WidgetsLibrary({super.key, this.space = '', this.onSpace});

  /// The space whose tab it is on; the first for any other id.
  final String space;

  /// The person went to the tab of another space.
  final ValueChanged<String>? onSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(mySpacesProvider);
    final spaces = read.value ?? const <Workspace>[];
    return Material(
      color: Colors.transparent,
      child: DefaultTabController(
        key: ValueKey(spaces.length),
        length: spaces.length,
        child: _TabAt(
          index: math.max(0, spaces.indexWhere((s) => s.id == space)),
          onTab: (i) => onSpace?.call(i == 0 ? '' : spaces[i].id),
          child: SheetBody(
            top: _top(context, ref, spaces),
            // The lists lie in the pages of the tabs.
            depth: 1,
            body: _body(context, read),
          ),
        ),
      ),
    );
  }

  Widget _top(BuildContext context, WidgetRef ref, List<Workspace> spaces) {
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(20, compact ? 8 : 16, 16, 0)),
          child: PanelHeader(
            title: context.l10n.widgetsWindows,
            subtitle: context.l10n.pinnedWidgetsAndWindowsFromEvery,
            onClose: () => Navigator.of(context).maybePop(),
            actions: [
              RoundAction(
                icon: AppIcons.refreshCw,
                tooltip: context.l10n.refresh,
                onPressed: () => ref
                  ..invalidate(mySpacesProvider)
                  ..invalidate(libraryPinsProvider),
              ),
            ],
          ),
        ),
        if (spaces.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(12, 8, 12, 0)),
            child: Builder(
              builder: (context) => SegmentedTabBar(
                controller: DefaultTabController.of(context),
                compact: compact,
                labels: [for (final s in spaces) s.name],
                icons: [for (final _ in spaces) AppIcons.boxes],
              ),
            ),
          ),
      ],
    );
  }

  Widget _body(BuildContext context, AsyncValue<List<Workspace>> read) {
    if (read.isLoading && !read.hasValue) return const SkeletonList(itemCount: 6);
    if (!read.hasValue) {
      return PanelEmpty(
        icon: AppIcons.cloudOff,
        title: context.l10n.couldNotLoad,
        message: context.l10n.couldNotLoadWorkspaces,
      );
    }
    final spaces = read.requireValue;
    if (spaces.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.miniApps,
        title: context.l10n.noWorkspacesYet,
        message: context.l10n.joinOrCreateAWorkspaceTo,
      );
    }
    return TabBarView(
      children: [
        for (final space in spaces)
          _SpacePins(
            space: space,
            onOpenSpace: () => unawaited(AppRoutes.current.openSpace(context, id: space.id, name: space.name)),
          ),
      ],
    );
  }
}

/// Keeps the tabs around it on [index], and says when the person goes to
/// another, by a tap or a swipe.
class _TabAt extends StatefulWidget {
  const _TabAt({required this.index, required this.onTab, required this.child});
  final int index;
  final ValueChanged<int> onTab;
  final Widget child;

  @override
  State<_TabAt> createState() => _TabAtState();
}

class _TabAtState extends State<_TabAt> {
  TabController? _tabs;
  int _said = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final tabs = DefaultTabController.of(context);
    if (tabs == _tabs) return;
    _tabs?.removeListener(_turned);
    _tabs = tabs;
    _follow();
    tabs.addListener(_turned);
  }

  @override
  void didUpdateWidget(_TabAt old) {
    super.didUpdateWidget(old);
    if (widget.index != old.index) _follow();
  }

  void _follow() {
    if (widget.index >= _tabs!.length) return;
    _said = widget.index;
    _tabs!.index = widget.index;
  }

  void _turned() {
    final tabs = _tabs!;
    if (tabs.indexIsChanging || tabs.index == _said) return;
    widget.onTab(_said = tabs.index);
  }

  @override
  void dispose() {
    _tabs?.removeListener(_turned);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _SpacePins extends ConsumerWidget {
  const _SpacePins({required this.space, required this.onOpenSpace});

  final Workspace space;
  final VoidCallback onOpenSpace;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(libraryPinsProvider(space.id));
    final loading = read.isLoading;
    final pins = read.value ?? const <LibraryPin>[];
    if (pins.isEmpty) {
      return PanelEmpty(
        icon: AppIcons.pin,
        title: loading ? context.l10n.loadingPinnedWindows : context.l10n.nothingPinnedYet,
        message: loading ? context.l10n.lookingThrough(space.name) : context.l10n.pinAWindowFromADesk(space.name),
      );
    }
    return CustomScrollView(
      slivers: [
        SliverPadding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 16)),
          sliver: SliverToBoxAdapter(
            child: SectionTitle(
              context.l10n.pinnedIn(pins.length, space.name),
              more: context.l10n.openWorkspace,
              onMore: onOpenSpace,
            ),
          ),
        ),
        SliverPadding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 20)),
          sliver: SliverListCard(
            itemCount: pins.length,
            itemBuilder: (context, i) => _PinRow(item: pins[i], onOpen: onOpenSpace),
          ),
        ),
      ],
    );
  }
}

class _PinRow extends StatelessWidget {
  const _PinRow({required this.item, required this.onOpen});

  final LibraryPin item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final detail = [
      if (item.room.isNotEmpty) item.room,
      if (item.pin.argsSummary.isNotEmpty) item.pin.argsSummary,
    ].join(' · ');
    return AppRow(
      title: item.pin.label.isEmpty ? context.l10n.window : item.pin.label,
      leading: ToolAvatar(tool: item.pin.tool, name: item.pin.name, size: 44),
      subtitle: detail.isEmpty
          ? null
          : Text(detail, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
      end: const RowArrow(),
      onTap: onOpen,
    );
  }
}
