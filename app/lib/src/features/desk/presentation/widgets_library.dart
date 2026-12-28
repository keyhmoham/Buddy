import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/sheet_body.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/space.dart';
import '../data/library_pins.dart';
import 'tool_avatar.dart';

/// Opens the widgets / windows library: a bottom sheet on phones, a
/// full-height sheet stuck to the trailing edge on desktop. Tabs are one
/// per workspace; each tab is a grid
/// of that space's pinned desk widgets and windows.
Future<void> showWidgetsLibrary(BuildContext context, {ValueChanged<String>? onOpenSpace}) {
  return showFloatingPanel(
    context,
    _WidgetsLibraryPanel(onOpenSpace: onOpenSpace),
    maxWidth: 980,
    maxHeight: 760,
    barrierLabel: context.l10n.closeWidgetsLibrary,
  );
}

class _WidgetsLibraryPanel extends ConsumerWidget {
  const _WidgetsLibraryPanel({this.onOpenSpace});
  final ValueChanged<String>? onOpenSpace;

  void _openSpace(BuildContext context, String name) {
    Navigator.of(context).maybePop();
    onOpenSpace?.call(name);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = ref.watch(mySpacesProvider);
    final compact = MediaQuery.sizeOf(context).width < Breakpoints.expanded;
    return Material(
      color: Colors.transparent,
      child: SheetBody(
        top: Column(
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
          ],
        ),
        body: _body(context, read),
      ),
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
    return DefaultTabController(
      key: ValueKey(spaces.length),
      length: spaces.length,
      child: Builder(builder: (context) => _tabs(context, spaces)),
    );
  }

  Widget _tabs(BuildContext context, List<Workspace> spaces) {
    final controller = DefaultTabController.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(12, 8, 12, 8)),
          child: SegmentedTabBar(
            controller: controller,
            compact: MediaQuery.sizeOf(context).width < Breakpoints.expanded,
            labels: [for (final s in spaces) s.name],
            icons: [for (final _ in spaces) AppIcons.boxes],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: controller,
            children: [
              for (final space in spaces) _SpacePins(space: space, onOpenSpace: () => _openSpace(context, space.name)),
            ],
          ),
        ),
      ],
    );
  }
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
