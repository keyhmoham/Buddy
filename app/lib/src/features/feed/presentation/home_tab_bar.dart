import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/props/layout_props.dart';
import '../../../design/customization/props/shape_props.dart';
import '../../../design/customization/props/size_props.dart';
import '../../../design/customization/props/surface_props.dart';
import '../../../design/customization/props/text_props.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/theme/shell_layout_builder.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../shared/pet/decillion_look.dart';
import '../../../shared/pet/pet.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../design/customization/app_style.dart';

/// The places of the app on a phone: a capsule that floats over the page, or a
/// bar at its edge, as the theme has it. The chosen place has a soft mark
/// behind it.
class HomeTabBar extends StatelessWidget {
  const HomeTabBar({
    super.key,
    required this.selectedSlot,
    required this.onSelect,
    this.assistant,
    this.assistantUserId = '',
    this.onOpenAssistant,
  });

  /// Space between the capsule and the screen edge or home indicator.
  static const floatGap = 12.0;

  /// How far the bar reaches up from the bottom of the screen.
  static double occupied(BuildContext context) {
    if (themeSlotDisabled(context, ThemeChromeSlots.homeTabBar)) return 0;
    return context.style(SizeProps.navigation) +
        (_attached(context) ? 0 : floatGap) +
        MediaQuery.viewPaddingOf(context).bottom;
  }

  static bool _attached(BuildContext context) =>
      context.style(LayoutProps.navigation) == NavigationLook.attached;

  final String selectedSlot;
  final ValueChanged<String> onSelect;

  /// The assistant's chat. Its avatar is the round button beside the pill; null
  /// (still loading) shows a spark in its place.
  final ChatSummary? assistant;
  final String assistantUserId;

  /// Opens the assistant. Without it there is no round button.
  final VoidCallback? onOpenAssistant;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final height = style(SizeProps.navigation);
    final attached = _attached(context);
    final places = _Places(
      tabs: homePhoneTabsOf(context),
      selectedSlot: selectedSlot,
      onSelect: onSelect,
      spread: attached,
    );
    final assistant = onOpenAssistant == null
        ? null
        : _AssistantFab(
            size: height,
            floats: !attached,
            chat: this.assistant,
            userId: assistantUserId,
            onTap: onOpenAssistant!,
          );
    final first = style(LayoutProps.assistant) == Side.start;
    final below = MediaQuery.viewPaddingOf(context).bottom;
    if (attached) {
      final line = style.line(ShapeProps.floatLine);
      return DecoratedBox(
        decoration: BoxDecoration(
          boxShadow: style.shadow(SurfaceProps.floatShadow),
        ),
        child: Material(
          color: context.palette.card,
          shape: Border(
            top: line == BorderSide.none
                ? BorderSide(color: context.palette.paneLine)
                : line,
          ),
          child: Padding(
            padding: EdgeInsets.only(bottom: below),
            child: SizedBox(
              height: height,
              child: Row(
                children: [
                  if (first) ?assistant,
                  Expanded(child: places),
                  if (!first) ?assistant,
                ],
              ),
            ),
          ),
        ),
      );
    }
    final corners = BorderRadius.circular(style(ShapeProps.bar));
    final pill = DecoratedBox(
      decoration: ShapeDecoration(
        shape: context.style.shapeOf(corners),
        shadows: style.shadow(SurfaceProps.floatShadow),
      ),
      child: GlassSurface(
        borderRadius: corners,
        child: SizedBox(height: height, child: places),
      ),
    );
    return Padding(
      padding: EdgeInsets.only(bottom: floatGap + below),
      child: Center(
        // A narrow window or a theme with more places scales the pair down
        // instead of overflowing.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: context.space(10),
            children: [
              if (first) ?assistant,
              pill,
              if (!first) ?assistant,
            ],
          ),
        ),
      ),
    );
  }
}

/// The places in a row, and the mark that slides to the chosen one.
class _Places extends StatelessWidget {
  const _Places({
    required this.tabs,
    required this.selectedSlot,
    required this.onSelect,
    required this.spread,
  });

  final List<ShellTabMeta> tabs;
  final String selectedSlot;
  final ValueChanged<String> onSelect;

  /// The places share the whole width, instead of each its own.
  final bool spread;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final chosen = tabs.indexWhere((t) => t.slot == selectedSlot);
    return Padding(
      padding: context.insets(const EdgeInsets.all(5)),
      child: LayoutBuilder(
        builder: (context, box) {
          final width = spread
              ? box.maxWidth / tabs.length
              : style(SizeProps.navigationTab);
          return SizedBox(
            width: width * tabs.length,
            child: Stack(
              children: [
                // `start`, not `left`: the tabs run right to left in Persian.
                AnimatedPositionedDirectional(
                  duration: context.motion(260),
                  curve: context.motionCurve,
                  start: width * (chosen < 0 ? 0 : chosen),
                  width: width,
                  top: 0,
                  bottom: 0,
                  child: DecoratedBox(
                    decoration: ShapeDecoration(
                      color: context.palette.soft,
                      shape: style.shape(style(ShapeProps.tabs)),
                    ),
                  ),
                ),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    for (final tab in tabs)
                      SizedBox(
                        width: width,
                        child: _HomeTabButton(
                          tab: tab,
                          selected: tab.slot == selectedSlot,
                          onTap: () => onSelect(tab.slot),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

/// The assistant's round button beside the tab pill: its own avatar on the
/// same glass, with its unread count or a working glow.
class _AssistantFab extends StatelessWidget {
  const _AssistantFab({
    required this.size,
    required this.floats,
    required this.chat,
    required this.userId,
    required this.onTap,
  });

  final double size;

  /// A surface of its own over the page, not a part of a bar.
  final bool floats;
  final ChatSummary? chat;
  final String userId;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = context.style;
    final corners = BorderRadius.circular(
      math.min(size / 2, style(ShapeProps.bar)),
    );
    final chat = this.chat;
    final avatarRadius = (size - 14) / 2;
    final unread = chat?.unread ?? 0;
    final working = chat?.working ?? false;
    return Semantics(
      button: true,
      label: appL10n.data('Assistant'),
      child: DecoratedBox(
        decoration: ShapeDecoration(
          shape: context.style.shapeOf(corners),
          shadows: floats ? style.shadow(SurfaceProps.floatShadow) : null,
        ),
        child: GlassSurface(
          key: const ValueKey('assistant-fab'),
          borderRadius: corners,
          border: floats,
          color: floats ? null : Colors.transparent,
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

class _HomeTabButton extends StatelessWidget {
  const _HomeTabButton({
    required this.tab,
    required this.selected,
    required this.onTap,
  });

  final ShellTabMeta tab;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final style = context.style, p = style.palette;
    final color = selected
        ? style(ColorProps.navigation) ?? p.onSoft
        : p.ink;
    final name = appL10n.data(tab.label);
    final named = switch (style(LayoutProps.navigationNames)) {
      NavigationNames.always => true,
      NavigationNames.chosen => selected,
      NavigationNames.never => false,
    };
    return Semantics(
      button: true,
      selected: selected,
      label: name,
      excludeSemantics: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        // Text the person made larger scales down to fit the bar instead of
        // overflowing it.
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(tab.icon, size: context.iconSize(22), color: color),
              if (named) ...[
                SizedBox(height: context.space(2)),
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.small,
                    height: 1.4,
                    fontWeight: selected
                        ? fontWeight(style(TextProps.titleWeight))
                        : context.weight(500),
                    color: color,
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
