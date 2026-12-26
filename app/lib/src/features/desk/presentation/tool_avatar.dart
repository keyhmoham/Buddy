import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/halo_avatar.dart';
import '../../../shared/widgets/avatar.dart';

/// A tool's mark: an icon that fits its name, on a tonal well whose hue is
/// derived from the **active pack palette** (stable per tool id).
class ToolAvatar extends StatelessWidget {
  const ToolAvatar({
    super.key,
    required this.tool,
    required this.name,
    this.size = 36,
    this.selected = false,
  });

  final String tool;
  final String name;
  final double size;

  /// Filled with the tool's strong color, the shape squarer (M3 expressive
  /// selection: color and shape change together).
  final bool selected;

  /// The pictures the tools were given, by tool (bot) id, as the workspace's
  /// bots were last loaded. A tool with one shows it over its icon.
  static final ValueNotifier<Map<String, String>> pictures =
      ValueNotifier(const {});

  /// Records the pictures of [avatars] (bot id → picture), keeping others.
  static void remember(Map<String, String> avatars) {
    final next = {...pictures.value};
    avatars.forEach((id, avatar) {
      if (avatar.isEmpty) {
        next.remove(id);
      } else {
        next[id] = avatar;
      }
    });
    if (!mapEquals(next, pictures.value)) pictures.value = next;
  }

  /// Pack-aware accent for [tool] (replaces the old private seed palette).
  static Color accentFor(BuildContext context, String tool) =>
      ThemeRoles.identity(context, tool);

  /// Legacy helper for call sites without a [BuildContext]. Prefer [accentFor].
  /// Uses a neutral seed — decorative tool colour comes from [accentFor].
  static ColorScheme schemeFor(String tool, Brightness brightness) =>
      ColorScheme.fromSeed(
        seedColor: AppColors.primary,
        brightness: brightness,
      );

  static IconData iconFor(String name) {
    final n = name.toLowerCase();
    bool has(List<String> words) => words.any(n.contains);
    if (n == 'widgets') return AppIcons.layoutDashboard;
    if (n == 'web pages') return AppIcons.globe;
    if (n == 'files') return AppIcons.folders;
    if (n == 'computer') return AppIcons.monitor;
    if (has(['weather', 'forecast', 'climate'])) return AppIcons.sun;
    if (has(['market', 'store', 'catalog', 'listing'])) {
      return AppIcons.store;
    }
    if (has(['wallet', 'bank', 'finance', 'billing'])) {
      return AppIcons.wallet;
    }
    if (has(['chart', 'analytic', 'stats', 'metric', 'dashboard'])) {
      return AppIcons.chartNoAxesCombined;
    }
    if (has(['news', 'feed', 'rss'])) return AppIcons.newspaper;
    if (has(['map', 'geo', 'place', 'location'])) return AppIcons.map;
    if (has(['calendar', 'event', 'schedule'])) return AppIcons.calendar;
    if (has(['mail', 'email', 'inbox'])) return AppIcons.mail;
    if (has(['git', 'code', 'repo', 'wiki', 'dev'])) return AppIcons.code;
    if (has(['search', 'find'])) return AppIcons.search;
    if (has(['note', 'doc', 'file', 'drive'])) return AppIcons.fileText;
    if (has(['music', 'audio', 'sound'])) return AppIcons.music;
    if (has(['image', 'photo', 'video'])) return AppIcons.images;
    if (has(['chat', 'message', 'slack'])) return AppIcons.messagesSquare;
    if (has(['sandbox', 'terminal', 'shell'])) return AppIcons.terminal;
    if (has(['translate', 'language'])) return AppIcons.languages;
    return AppIcons.miniApps;
  }

  @override
  Widget build(BuildContext context) {
    final ambient = Theme.of(context).colorScheme;
    final accent = accentFor(context, tool);
    final corners = context.avatarBorderRadius(size);
    final well = selected
        ? accent
        : Color.alphaBlend(accent.withValues(alpha: .16), ambient.surface);
    final ink = selected ? ambient.onPrimary : accent;
    final mark = AnimatedContainer(
      duration: context.motion(320),
      curve: Curves.easeOutBack,
      width: size,
      height: size,
      decoration: ShapeDecoration(
        color: well,
        shape: context.style.shapeOf(corners),
      ),
      child: Icon(iconFor(name), size: size * .54, color: ink),
    );
    return HaloRing(
      accent: accent,
      borderRadius: corners,
      child: ValueListenableBuilder<Map<String, String>>(
        valueListenable: pictures,
        builder: (context, avatars, _) => AvatarPicture(
            avatar: avatars[tool],
            size: size,
            borderRadius: corners,
            fallback: mark),
      ),
    );
  }
}
