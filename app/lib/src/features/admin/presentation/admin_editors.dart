import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_rows.dart';

/// The full-screen frame of a detail view: an avatar header, tabs, and
/// the selected tab's content.
class DetailFrame extends StatelessWidget {
  const DetailFrame({
    super.key,
    required this.title,
    required this.subtitle,
    required this.avatar,
    required this.tabs,
    required this.tab,
    required this.onTab,
    required this.onRefresh,
    required this.menu,
    required this.loading,
    required this.child,
  });
  final String title;
  final String subtitle;
  final Widget avatar;
  final List<(String, IconData)> tabs;
  final int tab;
  final ValueChanged<int> onTab;
  final VoidCallback onRefresh;
  final Widget menu;
  final bool loading;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    return Builder(
      builder: (context) => Dialog.fullscreen(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        child: DefaultTabController(
          length: tabs.length,
          initialIndex: tab,
          child: Scaffold(
            backgroundColor: context.surfaceColor(SurfaceRole.page),
            appBar: PageAppBar(
              leading: IconButton(
                tooltip: context.l10n.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close),
              ),
              title: Text(title),
              actions: [
                IconButton(tooltip: context.l10n.refresh, onPressed: onRefresh, icon: const Icon(AppIcons.refreshCw)),
                menu,
              ],
              bottom: PreferredSize(
                preferredSize: const Size.fromHeight(64),
                child: Padding(
                  padding: context.insets(const EdgeInsets.fromLTRB(12, 0, 12, 4)),
                  child: SegmentedTabBar(
                    width: 600,
                    compact: narrow,
                    onTap: onTab,
                    labels: [for (final (label, _) in tabs) label],
                    icons: [for (final (_, icon) in tabs) icon],
                  ),
                ),
              ),
            ),
            body: loading
                ? const SkeletonPage()
                : AnimatedSwitcher(
                    duration: context.motion(220),
                    child: ListView(
                      key: ValueKey(tab),
                      padding: context.insets(EdgeInsets.symmetric(horizontal: narrow ? 16 : 28, vertical: 20)),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1100),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                if (tab == 0) ...[
                                  ListCard(
                                    children: [
                                      ConsoleRow(leading: avatar, title: title, subtitle: subtitle, copyable: true),
                                    ],
                                  ),
                                  SizedBox(height: context.space(16)),
                                ],
                                child,
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// The picture of a person, project, agent or app row, as the node sends it
/// (its avatar, a project's avatar id, a profile's or a descriptor's).
String avatarOf(dynamic row) {
  final m = asJsonMap(row);
  for (final v in [
    m['avatar'],
    m['avatar_id'],
    asJsonMap(m['profile'])['avatar'],
    asJsonMap(m['descriptor'])['avatar'],
  ]) {
    final s = v is String ? v.trim() : '';
    if (s.isNotEmpty && !RegExp(r'^0+$').hasMatch(s)) return s;
  }
  return '';
}
