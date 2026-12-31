import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/my_places.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/props/layout_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/widgets/glow_painter.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../shared/brand/app_brand.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/floating_app_bar_layout.dart';
import '../../../shared/widgets/notifications_menu.dart';
import '../../chats/presentation/messenger_panel.dart';
import '../../settings/presentation/settings_entry.dart';
import 'explore_page.dart';
import 'home_bar.dart';
import 'home_tab_bar.dart';

/// The home of a phone: Chats, Explore, You and the pages of the theme, each a
/// tab of the pill that floats over them, with the assistant's own round
/// button beside it.
///
/// Every tab stays as it was left. Which one shows is not kept here but said
/// by the address.
class HomeTabs extends ConsumerWidget {
  const HomeTabs({
    super.key,
    required this.slot,
    required this.onSelect,
    required this.chatTab,
    required this.onChatTab,
    required this.ask,
    required this.onAsked,
    required this.onOpenAssistant,
  });

  /// The tab that shows, by the name a theme knows it by ([FeatureSlots]).
  final String slot;
  final ValueChanged<String> onSelect;

  /// See [MessengerPanel.tab] and [MessengerPanel.onTab].
  final String? chatTab;
  final ValueChanged<String> onChatTab;

  /// See [ExplorePage.ask] and [ExplorePage.onAsked].
  final ExploreAsk? ask;
  final ValueChanged<ExploreAsk> onAsked;

  /// Opens the assistant, with words to start with.
  final ValueChanged<String> onOpenAssistant;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final tabs = homePhoneTabsOf(context);
    final shown = tabs.isEmpty ? 0 : tabs.indexWhere((t) => t.slot == slot).clamp(0, tabs.length - 1);
    final slotShown = tabs.isEmpty ? slot : tabs[shown].slot;
    // Each tab has its own top. A bar floats over them only when the theme
    // brings one of its own.
    final ownBar =
        themeSlotSurface(context, ThemeChromeSlots.floatingAppBar) != null ||
        themeSlotSurface(context, FeatureSlots.workspaceHeader) != null;
    final barInset = ownBar ? FloatingAppBarLayout.contentInsetOf(context, true) : 0.0;
    // The tabs reach under the status bar, so the top of one that lifts is one
    // surface with it.
    final status = MediaQuery.paddingOf(context).top;
    return Scaffold(
      extendBody: true,
      body: Stack(
        children: [
          if (ThemeChrome.paintsAtmosphere(context))
            Positioned.fill(child: CustomPaint(painter: GlowPainter(scheme.primary, scheme.tertiary))),
          Positioned.fill(
            child: MediaQuery.removePadding(
              context: context,
              removeTop: true,
              child: IndexedStack(
                index: shown,
                sizing: StackFit.expand,
                children: [
                  for (final tab in tabs)
                    _tab(context, tab.slot, status: status, barInset: barInset, shown: tab.slot == slotShown),
                ],
              ),
            ),
          ),
          if (ownBar)
            const SafeArea(
              bottom: false,
              child: ThemeSlotHost(
                slot: ThemeChromeSlots.floatingAppBar,
                child: ThemeSlotHost(slot: FeatureSlots.workspaceHeader, child: HomeBar(compact: true)),
              ),
            ),
          // What scrolls under the pill fades into the page before it.
          if (context.style(LayoutProps.navigation) == NavigationLook.floating) const _Fade(),
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: ThemeSlotHost(
              slot: ThemeChromeSlots.homeTabBar,
              child: HomeTabBar(
                selectedSlot: slotShown,
                onSelect: onSelect,
                assistant: ref.watch(assistantChatProvider).value,
                assistantUserId: ref.watch(accountIdProvider),
                onOpenAssistant: () => onOpenAssistant(''),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _tab(
    BuildContext context,
    String slot, {
    required double status,
    required double barInset,
    required bool shown,
  }) => switch (slot) {
    FeatureSlots.homeChats => Padding(
      padding: EdgeInsets.only(top: status),
      child: MessengerPanel(topContentInset: barInset, bell: const NotificationsBell(), tab: chatTab, onTab: onChatTab),
    ),
    FeatureSlots.homeExplore => ExplorePage(
      ask: ask,
      onAsked: onAsked,
      onAskAssistant: onOpenAssistant,
      phone: true,
      shown: shown,
      topInset: status + barInset,
    ),
    FeatureSlots.homeYou => _you(context, topInset: status + barInset),
    _ => switch (themeIslandOf(context, slot)) {
      final island? => Padding(
        padding: EdgeInsets.only(top: status + barInset),
        child: ThemeIslandHost(island: island),
      ),
      null => const SizedBox.shrink(),
    },
  };

  /// You: the account and the list of the settings.
  Widget _you(BuildContext context, {required double topInset}) => ThemeSlotHost(
    slot: FeatureSlots.homeYou,
    child: ScrollEdges(
      inset: EdgeInsets.fromLTRB(context.metrics.gutter, topInset + context.metrics.barTop, context.metrics.gutter, 0),
      top: PageTop(title: context.l10n.you, leading: const TootiLogo(), actions: const [NotificationsBell()]),
      child: PlaceAccent(ColorProps.settings, child: YouPage(bottomInset: 16 + HomeTabBar.occupied(context))),
    ),
  );
}

class _Fade extends StatelessWidget {
  const _Fade();

  @override
  Widget build(BuildContext context) {
    final page = context.palette.page;
    return Positioned(
      left: 0,
      right: 0,
      bottom: 0,
      height: 120 + MediaQuery.viewPaddingOf(context).bottom,
      child: IgnorePointer(
        child: DecoratedBox(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              stops: const [0, .62],
              colors: [page.withValues(alpha: 0), page],
            ),
          ),
        ),
      ),
    );
  }
}
