import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/avatar_face.dart';
import '../../../design/widgets/halo_ring.dart';
import '../../../shared/widgets/avatar.dart';
import '../data/tool_pictures.dart';

/// A tool's mark: an icon that fits its name, on a tonal well whose hue is
/// derived from the **active pack palette** (stable per tool id).
class ToolAvatar extends ConsumerWidget {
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
  Widget build(BuildContext context, WidgetRef ref) {
    final ambient = Theme.of(context).colorScheme;
    final accent = ThemeRoles.identity(context);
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
      child: AvatarFace(
        size: size,
        borderRadius: corners,
        // A tool with a picture shows it over its icon.
        foregroundImage: ref.watch(pictureProvider)(ref.watch(toolPicturesProvider.select((all) => all[tool]))),
        child: mark,
      ),
    );
  }
}
