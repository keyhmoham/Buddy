import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/page_app_bar.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/panel_header.dart';

/// The pages of a console that belong together, by the names and icons they
/// have in its menu.
typedef ConsoleGroup = ({String label, List<({String label, IconData icon})> pages});

/// A console: many pages about one thing, with their menu beside the page, or
/// in a drawer on a phone.
class ConsoleFrame extends StatelessWidget {
  const ConsoleFrame({
    super.key,
    required this.name,
    required this.groups,
    required this.selected,
    required this.onSelect,
    required this.title,
    required this.hint,
    required this.closeLabel,
    required this.onClose,
    this.actions = const [],
    this.menuTop,
    required this.child,
  });
  final String name;
  final List<ConsoleGroup> groups;

  /// The group and the page in it that is shown.
  final (int, int) selected;
  final void Function(int group, int page) onSelect;
  final String title, hint;
  final String closeLabel;
  final VoidCallback onClose;
  final List<Widget> actions;

  /// Over the pages in the menu: whose console it is.
  final Widget? menuTop;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final page = context.surfaceColor(SurfaceRole.page);
    if (MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
      return Scaffold(
        backgroundColor: page,
        body: SafeArea(
          child: Row(
            children: [
              SizedBox(
                width: 288,
                child: GlassSurface(
                  overlay: true,
                  borderRadius: BorderRadius.zero,
                  border: false,
                  child: _menu(context, onSelect),
                ),
              ),
              Expanded(
                child: Column(
                  children: [
                    Padding(
                      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(32, 20, 20, 12)),
                      child: PanelHeader(title: title, subtitle: hint, actions: actions, onClose: onClose),
                    ),
                    Expanded(child: child),
                  ],
                ),
              ),
            ],
          ),
        ),
      );
    }
    return Scaffold(
      backgroundColor: page,
      drawer: Drawer(
        backgroundColor: Colors.transparent,
        child: GlassDrawerSurface(
          child: SafeArea(
            child: _menu(context, (group, page) {
              Navigator.pop(context);
              onSelect(group, page);
            }),
          ),
        ),
      ),
      appBar: PageAppBar(
        leading: Builder(
          builder: (context) => IconButton(
            tooltip: MaterialLocalizations.of(context).openAppDrawerTooltip,
            onPressed: () => Scaffold.of(context).openDrawer(),
            icon: const Icon(AppIcons.menu),
          ),
        ),
        title: Text(title),
        actions: [
          ...actions,
          IconButton(tooltip: closeLabel, onPressed: onClose, icon: const Icon(AppIcons.close)),
        ],
      ),
      body: child,
    );
  }

  Widget _menu(BuildContext context, void Function(int, int) pick) => ListView(
    padding: context.insets(const EdgeInsets.fromLTRB(12, 18, 12, 24)),
    children: [
      Padding(padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 8)), child: SheetTitle(name)),
      ?menuTop,
      for (final (g, group) in groups.indexed) ...[
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 16, 16, 6)),
          child: Text(context.l10n.data(group.label), style: SectionTitle.styleOf(context)),
        ),
        for (final (p, page) in group.pages.indexed)
          _MenuRow(
            label: context.l10n.data(page.label),
            icon: page.icon,
            selected: selected == (g, p),
            onTap: () => pick(g, p),
          ),
      ],
    ],
  );
}

class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.label, required this.icon, required this.selected, required this.onTap});
  final String label;
  final IconData icon;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final ink = selected ? ThemeRoles.selectedInk(context) : p.ink;
    return Semantics(
      selected: selected,
      button: true,
      child: Material(
        color: selected ? ThemeRoles.selectedFill(context) : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(width: context.space(16)),
                Icon(icon, size: context.iconSize(20), color: selected ? ink : p.secondary),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.body,
                      color: ink,
                      fontWeight: context.weight(selected ? 600 : 500),
                    ),
                  ),
                ),
                SizedBox(width: context.space(12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
