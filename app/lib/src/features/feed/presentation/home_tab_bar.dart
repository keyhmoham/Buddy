import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_surfaces.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/buddy_tokens.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/customization/shell_layout.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../shared/pet/decillion_look.dart';
import '../../../shared/pet/pet.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../design/widgets/app_fab.dart';
import '../../../design/widgets/row_parts.dart';

/// Floating pill of captioned tabs for the phone home. The bar itself is a
/// capsule; the selected tab is an M3 secondary-container indicator behind its
/// caption.
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({
    super.key,
    required this.selectedSlot,
    required this.onSelect,
    this.assistant,
    this.assistantUserId = '',
    this.onOpenAssistant,
  });

  /// Fallback height when the pack does not set [BuddyTokens.navHeight].
  static const height = 64.0;

  /// Width of one tab. The capsule hugs these instead of spanning the screen.
  static const tabWidth = 72.0;

  /// Space between the capsule and the screen edge or home indicator.
  static const floatGap = 12.0;

  static double _barHeight(BuildContext context) {
    final h = BuddyTokens.maybeOf(context)?.navHeight;
    return (h == null || h <= 0) ? height : h;
  }

  /// How far the pill reaches up from the bottom of the screen.
  static double occupied(BuildContext context) {
    if (themeSlotDisabled(context, ThemeChromeSlots.homeTabBar)) return 0;
    return _barHeight(context) +
        floatGap +
        MediaQuery.viewPaddingOf(context).bottom;
  }

  final String selectedSlot;
  final ValueChanged<String> onSelect;
  /// The assistant's chat. Its avatar is the round button beside the pill; null
  /// (still loading) shows a spark in its place.
  final ChatSummary? assistant;
  final String assistantUserId;

  /// Opens the assistant. Without it there is no round button.
  final VoidCallback? onOpenAssistant;

  static _HomeTabSpec _specFor(ShellTabMeta meta) {
    if (meta.slot == FeatureSlots.homeAssistant) {
      return _HomeTabSpec(
        meta.slot,
        appL10n.data(meta.label),
        icon: AppIcons.spark,
      );
    }
    if (meta.slot == FeatureSlots.homeYou) {
      return _HomeTabSpec(
        meta.slot,
        appL10n.data(meta.label),
        icon: AppIcons.person,
      );
    }
    if (meta.slot == FeatureSlots.homeChats) {
      return _HomeTabSpec(
        meta.slot,
        appL10n.data(meta.label),
        icon: AppIcons.chat,
      );
    }
    if (meta.slot == FeatureSlots.homeExplore) {
      return _HomeTabSpec(
        meta.slot,
        appL10n.data(meta.label),
        icon: AppIcons.compass,
      );
    }
    return _HomeTabSpec(meta.slot, appL10n.data(meta.label), glyph: meta.icon);
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final nav = tokens?.control('nav_pill');
    final capsuleRadius = nav?.borderRadius ?? BorderRadius.circular(999);
    final barH = _barHeight(context);
    final iconSize = tokens?.language.iconSize ?? 22;
    final metas = homePhoneTabsOf(context);
    final tabs = [for (final meta in metas) _specFor(meta)];
    if (tabs.isEmpty) {
      tabs.addAll([
        _HomeTabSpec(
          FeatureSlots.homeChats,
          context.l10n.chats,
          icon: AppIcons.chat,
        ),
        _HomeTabSpec(
          FeatureSlots.homeExplore,
          context.l10n.explore,
          icon: AppIcons.compass,
        ),
        _HomeTabSpec(
          FeatureSlots.homeYou,
          context.l10n.you,
          icon: AppIcons.person,
        ),
      ]);
    }
    final selectedIndex = tabs
        .indexWhere((s) => s.slot == selectedSlot)
        .clamp(0, tabs.length - 1);
    final pill = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: capsuleRadius,
        boxShadow:
            tokens?.language.shadow.resolve(scheme, accent: scheme.primary) ??
            AppFab.glowOf(scheme),
      ),
      child: GlassSurface(
        alpha: AppSurfaces.overlayAlphaResolved(tokens),
        blur: AppSurfaces.blurSigmaResolved(tokens),
        borderRadius: capsuleRadius,
        child: SizedBox(
          height: barH,
          child: Padding(
            padding: EdgeInsets.all(5),
            child: Stack(
              children: [
                // `start`, not `left`: the tabs run right to left in Persian.
                AnimatedPositionedDirectional(
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                  start: tabWidth * selectedIndex,
                  width: tabWidth,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: AppFab.tabIndicatorOf(scheme, tokens: tokens),
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final spec in tabs)
                      SizedBox(
                        width: tabWidth,
                        child: _HomeTabButton(
                          spec: spec,
                          selected: spec.slot == selectedSlot,
                          iconSize: iconSize,
                          onTap: () => onSelect(spec.slot),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(
        bottom: floatGap + MediaQuery.viewPaddingOf(context).bottom,
      ),
      child: Center(
        // A narrow window or a pack with extra tabs scales the pair down
        // instead of overflowing.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              pill,
              if (onOpenAssistant != null) ...[
                const SizedBox(width: 10),
                _AssistantFab(
                  size: barH,
                  chat: assistant,
                  userId: assistantUserId,
                  onTap: onOpenAssistant!,
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// The assistant's round button beside the tab pill: its own avatar on the
/// same glass, with its unread count or a working glow.
class _AssistantFab extends StatelessWidget {
  const _AssistantFab({
    required this.size,
    required this.chat,
    required this.userId,
    required this.onTap,
  });

  final double size;
  final ChatSummary? chat;
  final String userId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final chat = this.chat;
    final avatarRadius = (size - 14) / 2;
    final unread = chat?.unread ?? 0;
    final working = chat?.working ?? false;
    return Semantics(
      button: true,
      label: appL10n.data('Assistant'),
      child: DecoratedBox(
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          boxShadow:
              tokens?.language.shadow.resolve(scheme, accent: scheme.primary) ??
              AppFab.glowOf(scheme),
        ),
        child: GlassSurface(
          key: const ValueKey('assistant-fab'),
          alpha: AppSurfaces.overlayAlphaResolved(tokens),
          blur: AppSurfaces.blurSigmaResolved(tokens),
          borderRadius: BorderRadius.circular(size / 2),
          onTap: onTap,
          child: SizedBox(
            width: size,
            height: size,
            child: Stack(
              alignment: Alignment.center,
              clipBehavior: Clip.none,
              children: [
                // Decillion's own creature, busy while the assistant works.
                DecillionPet(
                  size: avatarRadius * 2,
                  mood: working ? PetMood.working : PetMood.idle,
                ),
                if (unread > 0)
                  PositionedDirectional(
                    top: 2,
                    end: 0,
                    child: UnreadCount(unread),
                  )
                else if (working)
                  PositionedDirectional(
                    top: 8,
                    end: 8,
                    child: Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: AppColors.successOf(context),
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _HomeTabSpec {
  const _HomeTabSpec(this.slot, this.label, {this.icon, this.glyph});

  final String slot;
  final String label;
  final IconData? icon;

  /// The icon of a tab a theme pack added.
  final IconData? glyph;
}

class _HomeTabButton extends StatelessWidget {
  const _HomeTabButton({
    required this.spec,
    required this.selected,
    required this.onTap,
    this.iconSize = 22,
  });

  final _HomeTabSpec spec;
  final bool selected;
  final VoidCallback onTap;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final color = selected
        ? AppFab.tabIndicatorInkOf(Theme.of(context).colorScheme)
        : context.palette.ink;
    return Semantics(
      button: true,
      selected: selected,
      label: spec.label,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // A pack can set a nav height shorter than icon + label; scale the
        // stack down to fit the pill instead of overflowing it.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (spec.icon case final IconData icon)
                Icon(icon, size: iconSize, color: color)
              else
                Icon(spec.glyph, size: iconSize, color: color),
              const SizedBox(height: 2),
              Text(
                spec.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: AppText.small,
                  height: 1.4,
                  fontWeight: selected
                      ? ThemeChrome.selectedNavWeight(context)
                      : FontWeight.w500,
                  color: color,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
