import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/feature_slots.dart';
import '../../design/customization/props/color_props.dart';
import '../../design/theme/place_accent.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../features/chats/presentation/chat_places.dart';
import '../../features/chats/presentation/messenger_panel.dart';
import '../../features/feed/presentation/explore_page.dart';
import '../../features/feed/presentation/home_tabs.dart';
import '../../features/settings/presentation/settings_entry.dart';
import '../../features/settings/presentation/settings_pane.dart';
import '../../shared/brand/app_brand.dart';
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import '../../shared/theme_slots/theme_slot_host.dart';
import '../../shared/widgets/notifications_menu.dart';
import 'app_place.dart';

/// Words for the assistant to start with.
class AssistantDraft {
  const AssistantDraft(this.words);
  final String words;

  static String of(Object? known) => known is AssistantDraft ? known.words : '';
}

/// What Explore is asked for at the address of [place]; null in another part
/// of the app.
ExploreAsk? _askAt(AppPlace place) => place.section != AppSection.explore
    ? null
    : (query: place.address.queryParameters['q'] ?? '', tab: place.address.queryParameters['tab'] ?? '');

/// Puts what the person searches for in the address, which stays the same
/// entry of the browser's history.
///
/// Nothing happens once another page is open: the address is that page's.
void _address(BuildContext context, AppPlace place, ExploreAsk ask) {
  final router = GoRouter.of(context), at = router.state;
  if (at.uri.path != place.address.path && at.uri.path != AppPaths.home) return;
  final to = Uri(
    path: place.address.path,
    queryParameters: ask.query.isEmpty && ask.tab.isEmpty
        ? null
        : {if (ask.query.isNotEmpty) 'q': ask.query, if (ask.tab.isNotEmpty) 'tab': ask.tab},
  );
  Router.neglect(context, () => router.go('$to', extra: at.extra));
}

/// The list of a part of the app: a page of its own, or with what was opened
/// from it at its side.
class PlaceList extends StatelessWidget {
  const PlaceList({super.key, required this.place, this.atSide = false});
  final AppPlace place;
  final bool atSide;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: context.surfaceColor(SurfaceRole.page),
    child: switch (place.section) {
      AppSection.chats => const MessengerPanel(bell: NotificationsBell()),
      AppSection.explore => ExplorePage(
        ask: _askAt(place),
        onAsked: (ask) => _address(context, place, ask),
        onAskAssistant: (words) => atSide
            ? AppRoutes.current.go(context, '${place.root}', known: AssistantDraft(words))
            : AppRoutes.current.open(context, AppPaths.assistant, known: AssistantDraft(words)),
      ),
      AppSection.settings => ThemeSlotHost(
        slot: FeatureSlots.homeYou,
        child: PlaceAccent(
          ColorProps.settings,
          child: YouPage(
            selected: atSide ? _settingAt(place) : null,
            top: PageTop(title: context.l10n.you, leading: const TootiLogo(), actions: const [NotificationsBell()]),
          ),
        ),
      ),
      AppSection.theme => SafeArea(
        child: switch (themeIslandOf(context, place.slot)) {
          final island? => ThemeIslandHost(island: island),
          null => const SizedBox.expand(),
        },
      ),
    },
  );
}

SettingsPane _settingAt(AppPlace place) =>
    SettingsPane.named(place.address.pathSegments.elementAtOrNull(1) ?? '') ?? SettingsPane.first;

/// The first page of every part of the app.
///
/// On a phone it is the home with its tabs, whichever tab the address names.
/// On a wide window it is the list of its part of the app; where that list
/// stands at the side, it is what is beside it until something is opened.
class PlaceHome extends StatelessWidget {
  const PlaceHome({super.key, required this.address, this.known});
  final Uri address;
  final Object? known;

  @override
  Widget build(BuildContext context) {
    final layout = PlaceScope.of(context);
    final place = AppPlace.of(address, phone: layout == PlaceLayout.phone);
    return switch (layout) {
      PlaceLayout.phone => HomeTabs(
        slot: place.slot,
        onSelect: (slot) => PlaceTabs.of(context).select(slot),
        ask: _askAt(place),
        onAsked: (ask) => _address(context, place, ask),
        onOpenAssistant: (words) => AppRoutes.current.open(context, AppPaths.assistant, known: AssistantDraft(words)),
      ),
      PlaceLayout.single => PlaceList(place: place),
      PlaceLayout.split => switch (place.section) {
        AppSection.explore => AssistantPlace(draft: AssistantDraft.of(known)),
        AppSection.settings => settingsPage(SettingsPane.first, beside: true),
        AppSection.chats || AppSection.theme => const ChatPlaceholder(),
      },
    };
  }
}

/// How a page inside a place turns to another part of the app.
class PlaceTabs extends InheritedWidget {
  const PlaceTabs({super.key, required this.select, required super.child});

  /// Turns to the tab a theme knows by this name.
  final ValueChanged<String> select;

  static PlaceTabs of(BuildContext context) => context.getInheritedWidgetOfExactType<PlaceTabs>()!;

  @override
  bool updateShouldNotify(PlaceTabs oldWidget) => false;
}
