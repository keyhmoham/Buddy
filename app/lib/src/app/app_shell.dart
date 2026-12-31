import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/l10n/l10n.dart';
import '../core/platform/platform_mode.dart';
import '../data/providers.dart';
import '../design/customization/app_style.dart';
import '../design/customization/props/color_props.dart';
import '../design/customization/props/layout_props.dart';
import '../design/customization/props/shape_props.dart';
import '../design/layout/app_layout.dart';
import '../design/layout/breakpoints.dart';
import '../design/layout/split_pane.dart';
import '../design/theme/shapes.dart';
import '../design/theme/style_context.dart';
import '../design/tokens/app_icons.dart';
import '../design/tokens/theme_surface.dart';
import '../features/assistant/presentation/assistant.dart';
import '../shared/navigation/app_paths.dart';
import '../shared/navigation/app_routes.dart';
import '../shared/pet/decillion_look.dart';
import '../shared/rich_text/post_links.dart';
import 'router/app_place.dart';
import 'router/place_list.dart';

/// The frame around the places of the app, which stays while the person goes
/// from one to the other.
///
/// A phone shows [child] alone: the pages of the place, over the tabs of the
/// home. Tablets and wider windows have the navigation rail (the assistant,
/// then icons with their labels underneath) and, where there is room, the list
/// of the place with [child] beside it. What is shown is said by the address
/// alone, so another size of the window lays the same place out anew.
class AppShell extends ConsumerStatefulWidget {
  const AppShell({super.key, required this.address, required this.child});

  /// The address of the place, whatever is open over it.
  final Uri address;

  /// The navigator with the pages of the place.
  final Widget child;

  @override
  ConsumerState<AppShell> createState() => _AppShellState();
}

class _AppShellState extends ConsumerState<AppShell> {
  /// The pages move between the layouts as they are.
  final _pages = GlobalKey();

  /// Where the person was last in each part of the app.
  final Map<AppSection, Uri> _last = {};

  @override
  void initState() {
    super.initState();
    // A post's author (or a shared post's original author) opens their
    // profile wherever the post shows.
    PostLinks.openAccount = (context, accountId, handle) =>
        unawaited(AppRoutes.current.open(context, AppPaths.person(accountId, handle: handle), known: handle));
    // On a desktop where the person let agents use this computer, keep
    // answering them.
    ref.read(hostAgentProvider).restore().ignore();
    unawaited(_firstDay());
  }

  /// On a person's first day the lead greets them in their home chat and
  /// asks what they work on; the setup checklist then shows what is left.
  Future<void> _firstDay() async {
    try {
      final out = await ref.read(tootiServiceProvider).invokeAction('proactive', 'first_day');
      if (!mounted || out is! Map || out['started'] != true) return;
      await AppRoutes.current.open(context, AppPaths.setup);
    } catch (_) {
      // No proactive work on this node.
    }
  }

  AppPlace _placeOf(Uri address) => AppPlace.of(address, phone: !AppWindowClass.of(context).hasNavigationRail);
  AppPlace get _place => _placeOf(widget.address);

  /// Turns to a part of the app, where the person left it; from anywhere in
  /// it, to its start.
  void _turnTo(AppSection section) {
    final now = _place;
    if (section == now.section) {
      if (!now.isRoot) AppRoutes.current.go(context, '${now.root}');
      return;
    }
    AppRoutes.current.go(context, '${_last[section] ?? section.path}');
  }

  /// Turns to a tab of the phone's home.
  void _turnToSlot(String slot) {
    if (slot == _place.slot) return;
    final section = AppSection.values.where((s) => s.slot == slot).firstOrNull;
    final to = section == null
        ? AppPaths.themeTab(slot)
        : '${_placeOf(_last[section] ?? Uri(path: section.path)).root}';
    AppRoutes.current.go(context, to);
  }

  /// The assistant opens in its own place: among the chats, or beside Explore.
  void _openAssistant() {
    final now = _place;
    if (now.section != AppSection.explore) return AppRoutes.current.go(context, AppPaths.assistant);
    AppRoutes.current.go(
      context,
      PlaceLayout.of(context, now.section) == PlaceLayout.split
          ? '${now.root}'
          : AppPaths.besideExplore(AppPaths.assistant),
    );
  }

  @override
  Widget build(BuildContext context) {
    final place = _place;
    _last[place.section] = place.address;
    // A platform's client starts on a page that has the whole window.
    final platform = PlatformMode.active && place.isStart;
    final layout = platform ? PlaceLayout.phone : PlaceLayout.of(context, place.section);
    final pages = PlaceTabs(
      select: _turnToSlot,
      child: PlaceScope(
        layout: layout,
        child: KeyedSubtree(key: _pages, child: widget.child),
      ),
    );
    return PopScope(
      canPop: platform || !place.isRoot || ref.watch(platformInfoProvider).value?.frontend == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) AppRoutes.current.go(context, AppPaths.home);
      },
      child: layout == PlaceLayout.phone ? pages : _withRail(context, place, layout, pages),
    );
  }

  Widget _withRail(BuildContext context, AppPlace place, PlaceLayout layout, Widget pages) {
    final media = MediaQuery.of(context);
    // What is beside the rail measures itself by the room it has there.
    final room = Size(media.size.width - AppLayout.navigationRailWidth, media.size.height);
    return AppWindowScope(
      widthClass: AppWindowClass.of(context),
      heightClass: AppHeightClass.fromHeight(room.height),
      child: _DesktopShell(
        section: place.section,
        onSelect: _turnTo,
        onSearch: () => unawaited(AppRoutes.current.open(context, AppPaths.find())),
        onAssistant: _openAssistant,
        body: MediaQuery(
          data: media.copyWith(size: room),
          child: _panes(
            context,
            place,
            room.width,
            split: layout == PlaceLayout.split,
            pages: AppPane(child: pages),
          ),
        ),
      ),
    );
  }

  /// The pages of [place] and, where they are [split], its list beside them.
  /// The width of the list is the person's to drag, and that of the chats and
  /// of Explore can be put away.
  Widget _panes(BuildContext context, AppPlace place, double total, {required bool split, required Widget pages}) {
    final l = context.l10n;
    final (name, label, least) = switch (place.section) {
      AppSection.chats => ('chats.list', l.chatsList, 240.0),
      AppSection.explore => ('home.feed', l.homeFeed, 280.0),
      _ => ('settings.list', l.settings, 280.0),
    };
    return SplitPane(
      storageKey: name,
      sideLabel: label,
      sideLeading: true,
      collapsible: place.section != AppSection.settings,
      minSideWidth: least,
      minMainWidth: AppLayout.flexiblePaneMin,
      total: total,
      defaultSideWidth: (total) => switch (place.section) {
        AppSection.chats => AppLayout.paneWidths(
          innerWidth: total,
          leading: true,
          trailing: false,
          list: context.style(LayoutProps.listWidth),
        ).leading,
        AppSection.explore => AppLayout.paneWidths(innerWidth: total, leading: false, trailing: true).trailing,
        _ => AppLayout.supportingPaneWidth,
      },
      side: split
          ? AppPane(
              child: PlaceList(key: ValueKey(place.section), place: place, atSide: true),
            )
          : null,
      main: pages,
    );
  }
}

/// The wide shell: a docked navigation rail around the
/// destination body, with standard keyboard shortcuts.
class _DesktopShell extends StatelessWidget {
  const _DesktopShell({
    required this.section,
    required this.onSelect,
    required this.onSearch,
    required this.onAssistant,
    required this.body,
  });

  final AppSection section;
  final ValueChanged<AppSection> onSelect;
  final VoidCallback onSearch;
  final VoidCallback onAssistant;
  final Widget body;

  /// What the rail leads to, from its top.
  static const _sections = [AppSection.chats, AppSection.explore, AppSection.settings];

  static List<AppDestination> get _destinations => <AppDestination>[
    AppDestination(label: appL10n.chats, icon: AppIcons.chat),
    AppDestination(label: appL10n.explore, icon: AppIcons.compass),
    AppDestination(label: appL10n.you, icon: AppIcons.person),
  ];

  Map<ShortcutActivator, VoidCallback> get _shortcuts {
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.keyK, meta: true): onSearch,
      const SingleActivator(LogicalKeyboardKey.keyK, control: true): onSearch,
      const SingleActivator(LogicalKeyboardKey.comma, meta: true): () => onSelect(AppSection.settings),
      const SingleActivator(LogicalKeyboardKey.comma, control: true): () => onSelect(AppSection.settings),
    };
    const digits = [LogicalKeyboardKey.digit1, LogicalKeyboardKey.digit2, LogicalKeyboardKey.digit3];
    for (final (i, key) in digits.indexed) {
      bindings[SingleActivator(key, meta: true)] = () => onSelect(_sections[i]);
      bindings[SingleActivator(key, control: true)] = () => onSelect(_sections[i]);
    }
    return bindings;
  }

  @override
  Widget build(BuildContext context) {
    final railLast = context.style(LayoutProps.rail) == Side.end;
    // One key, so that a theme with the rail on the other side moves it.
    final rail = AppRail(
      key: const ValueKey('rail'),
      destinations: _destinations,
      selectedIndex: _sections.indexOf(section),
      onSelect: (i) => onSelect(_sections[i]),
      onAssistant: onAssistant,
    );
    return CallbackShortcuts(
      bindings: _shortcuts,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: context.surfaceColor(SurfaceRole.page),
          body: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (!railLast) rail,
              Expanded(child: body),
              if (railLast) rail,
            ],
          ),
        ),
      ),
    );
  }
}

/// The places of the app at the side of a tablet or a desktop window, with the
/// assistant over them.
class AppRail extends StatelessWidget {
  const AppRail({
    super.key,
    required this.destinations,
    required this.selectedIndex,
    required this.onSelect,
    required this.onAssistant,
  });

  final List<AppDestination> destinations;
  final int selectedIndex;
  final ValueChanged<int> onSelect;
  final VoidCallback onAssistant;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Material(
      color: context.surfaceColor(SurfaceRole.pane),
      child: Container(
        width: AppLayout.navigationRailWidth,
        decoration: BoxDecoration(
          border: context.style(LayoutProps.rail) == Side.end
              ? BorderDirectional(start: BorderSide(color: p.paneLine))
              : BorderDirectional(end: BorderSide(color: p.paneLine)),
        ),
        child: SafeArea(
          child: SingleChildScrollView(
            padding: context.insets(const EdgeInsets.only(top: 16, bottom: 16)),
            child: Column(
              spacing: context.space(14),
              children: [
                Tooltip(
                  message: appL10n.data('Assistant'),
                  child: Semantics(
                    button: true,
                    label: appL10n.data('Assistant'),
                    excludeSemantics: true,
                    child: Material(
                      key: const ValueKey('rail-assistant'),
                      color: p.card,
                      shape: const CircleBorder(),
                      clipBehavior: Clip.antiAlias,
                      child: InkWell(
                        onTap: onAssistant,
                        child: const SizedBox.square(dimension: 52, child: Center(child: DecillionPet(size: 38))),
                      ),
                    ),
                  ),
                ),
                for (final (i, d) in destinations.indexed)
                  _RailItem(destination: d, selected: i == selectedIndex, onTap: () => onSelect(i)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _RailItem extends StatelessWidget {
  const _RailItem({required this.destination, required this.selected, required this.onTap});

  final AppDestination destination;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = selected ? context.style(ColorProps.navigation) ?? p.onSoft : p.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: destination.label,
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(context.corners(16)),
        child: SizedBox(
          width: 72,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedContainer(
                duration: context.motion(200),
                width: 56,
                height: 32,
                decoration: ShapeDecoration(
                  color: selected ? p.soft : p.soft.withValues(alpha: 0),
                  shape: context.style.shape(math.min(16, context.style(ShapeProps.tabs))),
                ),
                child: Icon(destination.icon, size: context.iconSize(22), color: ink),
              ),
              SizedBox(height: context.space(3)),
              Text(
                destination.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.text.small,
                  fontWeight: selected ? context.weight(700) : context.weight(500),
                  color: ink,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
