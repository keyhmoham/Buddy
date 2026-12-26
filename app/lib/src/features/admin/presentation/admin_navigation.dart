import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/sky_ui.dart';
import 'admin_screen.dart';
import 'admin_sections.dart';
import 'admin_widgets.dart';

/// The console's sections as a Material 3 navigation drawer: section
/// headings with pill-shaped destinations that fill in when selected.
class Navigation extends StatelessWidget {
  const Navigation({
    required this.selectedSection,
    required this.selectedPage,
    required this.onSelect,
    this.permanent = false,
  });
  final int selectedSection;
  final int selectedPage;
  final void Function(int, int) onSelect;
  final bool permanent;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    const sections = AdminScreenState.sections;
    final list = ListView(
      padding: context.insets(const EdgeInsets.fromLTRB(12, 18, 12, 24)),
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 8)),
          child: SkySectionHeader(
            icon: AppIcons.shieldUser,
            title: 'Buddy',
            subtitle: context.l10n.adminConsole,
            dense: true,
          ),
        ),
        for (var s = 0; s < sections.length; s++) ...[
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 18, 16, 6)),
            child: EyebrowLabel(context.l10n.data(sections[s].label), color: scheme.primary),
          ),
          for (var p = 0; p < sections[s].pages.length; p++)
            _NavTile(
              page: sections[s].pages[p],
              selected: s == selectedSection && p == selectedPage,
              onTap: () => onSelect(s, p),
            ),
        ],
      ],
    );
    if (permanent) {
      return GlassSurface(
        overlay: true,
        borderRadius: BorderRadius.zero,
        border: false,
        child: list,
      );
    }
    return Drawer(
      backgroundColor: Colors.transparent,
      child: GlassDrawerSurface(child: SafeArea(child: list)),
    );
  }
}

class _NavTile extends StatelessWidget {
  const _NavTile({
    required this.page,
    required this.selected,
    required this.onTap,
  });
  final AdminPage page;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected
        ? ThemeRoles.selectedInk(context)
        : scheme.onSurfaceVariant;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 1)),
      child: Material(
        color: selected ? ThemeRoles.selectedFill(context) : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Semantics(
            selected: selected,
            button: true,
            child: SizedBox(
              height: 48,
              child: Row(
                children: [
                  SizedBox(width: context.space(16)),
                  AnimatedSwitcher(
                    duration: context.motion(180),
                    child: Icon(
                      selected ? page.selectedIcon : page.icon,
                      key: ValueKey(selected),
                      size: context.iconSize(22),
                      color: color,
                    ),
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: AdminText(
                      context.l10n.data(page.label),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.body,
                        color: selected ? color : scheme.onSurface,
                        fontWeight: selected
                            ? context.weight(700)
                            : context.weight(500),
                      ),
                    ),
                  ),
                  SizedBox(width: context.space(12)),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class AdminSearch extends SearchDelegate<(int, int)?> {
  AdminSearch(this.entries);
  final List<(int, int, AdminPage)> entries;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(
      onPressed: () => query = '',
      icon: const Icon(AppIcons.close),
    ),
  ];
  @override
  Widget buildLeading(BuildContext context) => IconButton(
    onPressed: () => close(context, null),
    icon: const Icon(AppIcons.chevronBack),
  );
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final q = query.toLowerCase().trim();
    final shown = entries.where(
      (e) =>
          q.isEmpty || '${context.l10n.data(e.$3.label)} ${context.l10n.data(e.$3.hint)} ${e.$3.label}'.toLowerCase().contains(q),
    );
    return ListView(
      children: [
        for (final e in shown)
          ListTile(
            leading: Icon(e.$3.icon),
            title: AdminText(context.l10n.data(e.$3.label)),
            subtitle: AdminText(context.l10n.data(e.$3.hint)),
            onTap: () => close(context, (e.$1, e.$2)),
          ),
      ],
    );
  }
}
