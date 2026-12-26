import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import 'admin_cards.dart';
import 'admin_format.dart';
import 'admin_widgets.dart';
import '../../../design/theme/shapes.dart';

/// The full-screen frame of a detail view: an avatar header, tabs, and
/// the selected tab's content.
class DetailFrame extends StatelessWidget {
  const DetailFrame({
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
    final scheme = Theme.of(context).colorScheme;
    final narrow = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    return Builder(
      builder: (context) => Dialog.fullscreen(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        child: DefaultTabController(
          length: tabs.length,
          initialIndex: tab,
          child: Scaffold(
            backgroundColor: context.surfaceColor(SurfaceRole.page),
            appBar: AppBar(
              backgroundColor: context.surfaceColor(SurfaceRole.page),
              surfaceTintColor: Colors.transparent,
              toolbarHeight: 72,
              leading: IconButton(
                tooltip: context.l10n.close,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close),
              ),
              titleSpacing: 0,
              title: Row(
                children: [
                  avatar,
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AdminText(
                          title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.heading,
                            fontWeight: context.weight(700),
                          ),
                        ),
                        AdminText(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.small,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              actions: [
                IconButton(
                  tooltip: context.l10n.refresh,
                  onPressed: onRefresh,
                  icon: const Icon(AppIcons.refreshCw),
                ),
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
                      padding: context.insets(EdgeInsets.symmetric(
                        horizontal: narrow ? 16 : 28,
                        vertical: 20,
                      )),
                      children: [
                        Center(
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 1100),
                            child: child,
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

/// A small tonal label.
class AdminPageContentTag extends StatelessWidget {
  const AdminPageContentTag(this.text, {this.color, this.icon});
  final String text;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final tint = color ?? scheme.onSurfaceVariant;
    return Container(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 9, vertical: 4)),
      decoration: ShapeDecoration(
        color: color == null
            ? context.surfaceColor(SurfaceRole.inset)
            : tint.withValues(alpha: .15),
        shape: context.style.shapeOf(context.corners(12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: context.iconSize(13), color: color ?? scheme.primary),
            SizedBox(width: context.space(4)),
          ],
          Flexible(
            child: AdminText(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.text.small,
                fontWeight: context.weight(700),
                color: color ?? scheme.onSurface,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({required this.admin});
  final bool admin;
  @override
  Widget build(BuildContext context) => admin
      ? AdminPageContentTag(
          context.l10n.admin,
          color: Theme.of(context).colorScheme.primary,
          icon: AppIcons.shield,
        )
      : const AdminPageContentTag('Member');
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

Widget primaryCell(String primary, String secondary) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Builder(
      builder: (context) => AdminText(
        primary,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: context.weight(700)),
      ),
    ),
    if (secondary.isNotEmpty)
      Builder(
        builder: (context) => AdminText(
          secondary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: context.text.small,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
  ],
);

/// Searchable list of the projects that can be the platform admins space; it
/// pops the chosen one.
class _AdminsSpacePicker extends StatefulWidget {
  const _AdminsSpacePicker({required this.projects, required this.currentId});
  final List<Map<String, dynamic>> projects;
  final String currentId;

  @override
  State<_AdminsSpacePicker> createState() => _AdminsSpacePickerState();
}

class _AdminsSpacePickerState extends State<_AdminsSpacePicker> {
  final query = TextEditingController();

  @override
  void dispose() {
    query.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final q = query.text.trim().toLowerCase();
    final rows = widget.projects
        .where(
          (s) =>
              q.isEmpty ||
              '${s['name']} ${s['id']} ${asJsonMap(s['owner'])['handle']}'
                  .toLowerCase()
                  .contains(q),
        )
        .toList();
    return AlertDialog(
      icon: const Icon(AppIcons.shieldUser),
      title: AdminText(context.l10n.chooseTheAdminsSpace),
      content: SizedBox(
        width: 440,
        height: 420,
        child: Column(
          children: [
            TextField(
              controller: query,
              autofocus: true,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                prefixIcon: const Icon(AppIcons.search),
                hintText: context.l10n.searchTitleIdOrOwnerHandle,
              ),
            ),
            SizedBox(height: context.space(8)),
            Expanded(
              child: rows.isEmpty
                  ? Center(
                      child: AdminText(
                        widget.projects.isEmpty
                            ? context.l10n.noProjectsCreatedYet
                            : context.l10n.noProjectsMatch,
                      ),
                    )
                  : ListView.builder(
                      itemCount: rows.length,
                      itemBuilder: (context, i) {
                        final s = rows[i];
                        final selected = '${s['id']}' == widget.currentId;
                        return ListTile(
                          leading: AdminAvatar(
                            '${s['name'] ?? s['id']}',
                            size: 34,
                            icon: AppIcons.folder,
                            avatar: avatarOf(s),
                          ),
                          title: AdminText('${s['name'] ?? s['id']}'),
                          subtitle: AdminText('${owner(s)} · ${shortId(s['id'])}'),
                          trailing: selected
                              ? const Icon(AppIcons.check)
                              : null,
                          selected: selected,
                          onTap: () => Navigator.pop(context, s),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: AdminText(context.l10n.cancel),
        ),
      ],
    );
  }
}
