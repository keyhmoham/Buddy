import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/avatar_face.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../shared/app_dependencies.dart';

/// Rebuilds a row with the messengers it counts.
class RepoRow extends StatelessWidget implements SubtitledRow {
  const RepoRow({required this.repo, required this.builder});
  final Listenable repo;
  final WidgetBuilder builder;

  /// Never empty: it only says the row has a second line.
  @override
  String get subtitle => ' ';

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: repo, builder: (context, _) => builder(context));
}

/// Who is signed in; a tap opens the profile, where the picture is changed.
class AccountCard extends StatelessWidget {
  const AccountCard({this.dependencies, this.name = '', this.onTap});
  final AppDependencies? dependencies;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deps = dependencies;
    final session = deps?.sessionController.session;
    final handle = session?.handle ?? '';
    final shown = name.isNotEmpty ? name : handle;
    return ListCard(
      children: [
        AppRow(
          key: const ValueKey('you-account'),
          leading: AvatarFace(
            size: context.metrics.avatar,
            borderRadius: context.corners(16),
            backgroundColor: Colors.transparent,
            foregroundImage: deps?.service.avatarImage(
              deps.sessionController.avatar,
            ),
            child: LetterTile(shown),
          ),
          title: shown.isEmpty ? context.l10n.signedOut : shown,
          subtitle: handle.isEmpty
              ? null
              : Text(
                  '\u200E@$handle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
          end: onTap == null ? null : const RowArrow(),
          onTap: onTap,
        ),
      ],
    );
  }
}

/// A row that opens a related screen. Without [onTap] it is not available
/// yet, and says so instead of doing nothing when tapped.
class LinkTile extends StatelessWidget implements SubtitledRow {
  const LinkTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String label;
  @override
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => QuietTile(
    icon: icon,
    label: label,
    subtitle: subtitle,
    onTap: onTap,
    trailing: onTap == null
        ? SoftMetaChip(
            label: context.l10n.soon,
            accent: context.palette.secondary,
          )
        : null,
  );
}

/// A theme as a white card with a swatch of its colours; the one in use has an
/// edge.
class ThemeCard extends StatelessWidget {
  const ThemeCard({required this.pack, required this.selected, this.onTap});
  final ThemePack pack;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: p.card,
        shape: context.style.shape(context.corner(AppShape.inner), side: BorderSide(color: selected ? p.accent : p.card, width: 2)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(8, 8, 8, 10)),
            child: Column(
              children: [
                Container(
                  height: 64,
                  decoration: ShapeDecoration(
                    shape: context.style.shapeOf(context.corners(16)),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: pack.meta.previewColors.length > 1
                          ? pack.meta.previewColors
                          : [p.soft, p.accent],
                    ),
                  ),
                ),
                SizedBox(height: context.space(6)),
                Text(
                  context.l10n.dataLoose(pack.meta.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.label,
                    height: 1.55,
                    fontWeight: context.weight(600),
                    color: p.ink,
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

class AccentChoice extends StatelessWidget {
  const AccentChoice({
    required this.color,
    required this.selected,
    required this.onTap,
    required this.label,
  });
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? Icon(
                  AppIcons.check,
                  size: context.iconSize(20),
                  color: color.computeLuminance() > .45
                      ? Colors.black87
                      : Colors.white,
                )
              : null,
        ),
      ),
    ),
  );
}
