import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/space.dart';
import '../data/library_pins.dart';
import 'tool_avatar.dart';

/// Opens the widgets / windows library: a bottom sheet on phones, a
/// full-height sheet stuck to the trailing edge on desktop. Tabs are one
/// per workspace; each tab is a grid
/// of that space's pinned desk widgets and windows.
Future<void> showWidgetsLibrary(
  BuildContext context, {
  ValueChanged<String>? onOpenSpace,
}) {
  return showFloatingPanel(
    context,
    _WidgetsLibraryPanel(
      onOpenSpace: onOpenSpace,
    ),
    maxWidth: 980,
    maxHeight: 760,
    barrierLabel: context.l10n.closeWidgetsLibrary,
  );
}

class _WidgetsLibraryPanel extends ConsumerWidget {
  const _WidgetsLibraryPanel({
    this.onOpenSpace,
  });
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insetsDirectional(EdgeInsetsDirectional.fromSTEB(
              compact ? 12 : 20,
              compact ? 8 : 16,
              8,
              0,
            )),
            child: PanelHeader(
              icon: AppIcons.miniApps,
              title: context.l10n.widgetsWindows,
              subtitle: context.l10n.pinnedWidgetsAndWindowsFromEvery,
              onClose: () => Navigator.of(context).maybePop(),
              actions: [
                IconButton(
                  tooltip: context.l10n.refresh,
                  onPressed: () => ref
                    ..invalidate(mySpacesProvider)
                    ..invalidate(libraryPinsProvider),
                  icon: const Icon(AppIcons.refreshCw),
                ),
              ],
            ),
          ),
          if (read.isLoading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body(context, read)),
        ],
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
            icons: [
              for (final _ in spaces) AppIcons.boxes,
            ],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: controller,
            children: [
              for (final space in spaces)
                _SpacePinsGrid(
                  space: space,
                  onOpenSpace: () => _openSpace(context, space.name),
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _SpacePinsGrid extends ConsumerWidget {
  const _SpacePinsGrid({
    required this.space,
    required this.onOpenSpace,
  });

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
        message: loading
            ? context.l10n.lookingThrough(space.name)
            : context.l10n.pinAWindowFromADesk(space.name),
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 0, 12, 8)),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  context.l10n.pinnedIn(pins.length, space.name),
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
              ),
              TextButton.icon(
                onPressed: onOpenSpace,
                icon: Icon(AppIcons.externalLink, size: context.iconSize(16)),
                label: Text(context.l10n.openWorkspace),
              ),
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 20)),
            gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
              maxCrossAxisExtent: 220,
              mainAxisSpacing: 12,
              crossAxisSpacing: 12,
              childAspectRatio: .92,
            ),
            itemCount: pins.length,
            itemBuilder: (context, i) => _PinCard(
              item: pins[i],
              onOpen: onOpenSpace,
            ),
          ),
        ),
      ],
    );
  }
}

class _PinCard extends StatelessWidget {
  const _PinCard({required this.item, required this.onOpen});

  final LibraryPin item;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final detail = [
      if (item.room.isNotEmpty) item.room,
      if (item.pin.argsSummary.isNotEmpty) item.pin.argsSummary,
    ].join(' · ');
    final shape = ThemeChrome.cardShape(context);
    return Material(
      color: ThemeChrome.cardFillColor(context),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        customBorder: shape,
        onTap: onOpen,
        child: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(14, 14, 14, 12)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: ToolAvatar(
                  tool: item.pin.tool,
                  name: item.pin.name,
                  size: 40,
                ),
              ),
              SizedBox(height: context.space(12)),
              Text(
                item.pin.label.isEmpty ? context.l10n.window : item.pin.label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: context.weight(700),
                      height: 1.2,
                    ),
              ),
              if (detail.isNotEmpty) ...[
                SizedBox(height: context.space(4)),
                Text(
                  detail,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: scheme.onSurfaceVariant,
                      ),
                ),
              ],
              const Spacer(),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: Icon(
                  AppIcons.pinFilled,
                  size: context.iconSize(16),
                  color: scheme.primary.withValues(alpha: .85),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
