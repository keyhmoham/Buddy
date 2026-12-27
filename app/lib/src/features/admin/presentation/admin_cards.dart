import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import 'admin_tone.dart';
import 'admin_widgets.dart';

/// A key figure. [progress] adds a thin meter under the value, [footer] any
/// small visual (a sparkline, a stacked bar).
class AdminStatCard extends StatelessWidget {
  const AdminStatCard({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.onTap,
    this.tone,
    this.progress,
    this.footer,
  });

  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? tone;
  final double? progress;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = tone ?? scheme.primary;
    final body = Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(18, 16, 18, 16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (icon != null) ...[
                Container(
                  width: 36,
                  height: 36,
                  decoration: ShapeDecoration(
                    color: accent.withValues(alpha: .16),
                    shape: context.style.shapeOf(context.corners(12)),
                  ),
                  child: Icon(icon, size: context.iconSize(19), color: accent),
                ),
                SizedBox(width: context.space(10)),
              ],
              Expanded(
                child: Text(
                  context.l10n.dataLoose(label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: context.weight(600),
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
              if (onTap != null)
                Icon(AppIcons.arrowUpRight, size: context.iconSize(17), color: scheme.onSurfaceVariant),
            ],
          ),
          SizedBox(height: context.space(12)),
          // Live values cross-fade in place instead of re-rendering the card.
          AnimatedSwitcher(
            duration: context.motion(260),
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: SlideTransition(
                position: Tween(
                  begin: const Offset(0, .25),
                  end: Offset.zero,
                ).animate(CurvedAnimation(parent: animation, curve: Curves.easeOutCubic)),
                child: child,
              ),
            ),
            layoutBuilder: (current, previous) =>
                Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
            child: Text(
              context.l10n.dataLoose(value),
              key: ValueKey(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 30,
                height: 1.05,
                letterSpacing: -.6,
                color: tone ?? scheme.onSurface,
                fontWeight: context.weight(700),
              ),
            ),
          ),
          if (progress != null) ...[SizedBox(height: context.space(12)), AppMeter(value: progress!, color: accent)],
          if (hint != null) ...[
            SizedBox(height: context.space(8)),
            Text(
              context.l10n.dataLoose(hint!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(height: 1.3, fontSize: context.text.small, color: scheme.onSurfaceVariant),
            ),
          ],
          if (footer != null) ...[SizedBox(height: context.space(12)), footer!],
        ],
      ),
    );
    return GlassSurface(borderRadius: BorderRadius.circular(AppShape.innerOf(context) + 4), onTap: onTap, child: body);
  }
}

/// A titled tonal surface grouping related content.
class AdminSectionCard extends StatelessWidget {
  const AdminSectionCard({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.icon,
    this.padding,
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final Widget child;
  final EdgeInsets? padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Glass Material so list tiles inside the card paint ink on the frost.
    return GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(20, 18, 14, 0)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.iconSize(20), color: scheme.primary),
                  SizedBox(width: context.space(10)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        context.l10n.dataLoose(title),
                        style: TextStyle(
                          color: scheme.onSurface,
                          fontSize: context.text.lead,
                          fontWeight: context.weight(700),
                          letterSpacing: -.1,
                        ),
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: context.space(3)),
                        Text(
                          context.l10n.dataLoose(subtitle!),
                          style: TextStyle(color: scheme.onSurfaceVariant, fontSize: context.text.small, height: 1.3),
                        ),
                      ],
                    ],
                  ),
                ),
                ?trailing,
              ],
            ),
          ),
          SizedBox(height: trailing == null ? context.space(10) : context.space(4)),
          SizedBox(
            width: double.infinity,
            child: Padding(padding: padding ?? context.insets(const EdgeInsets.all(18)), child: child),
          ),
        ],
      ),
    );
  }
}

/// A prominent banner in the primary container colour.
class AdminHeroCard extends StatelessWidget {
  const AdminHeroCard({
    super.key,
    required this.title,
    required this.message,
    this.icon,
    this.visual,
    this.actions = const [],
    this.tone,
  });
  final String title;
  final String message;
  final IconData? icon;
  final Widget? visual;
  final List<Widget> actions;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = tone == null
        ? ThemeRoles.selectedFill(context)
        : Color.alphaBlend(tone!.withValues(alpha: .16), scheme.surface);
    final foreground = tone == null ? ThemeRoles.selectedInk(context) : scheme.onSurface;
    final text = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (icon != null) ...[
          Icon(icon, color: foreground, size: context.iconSize(28)),
          SizedBox(height: context.space(10)),
        ],
        Text(
          context.l10n.dataLoose(title),
          style: TextStyle(
            color: foreground,
            fontSize: context.text.title,
            height: 1.1,
            letterSpacing: -.5,
            fontWeight: context.weight(700),
          ),
        ),
        SizedBox(height: context.space(8)),
        Text(
          context.l10n.dataLoose(message),
          style: TextStyle(color: foreground.withValues(alpha: .82), fontSize: context.text.body, height: 1.35),
        ),
        if (actions.isNotEmpty) ...[
          SizedBox(height: context.space(16)),
          Wrap(spacing: context.space(8), runSpacing: context.space(8), children: actions),
        ],
      ],
    );
    return Container(
      padding: context.insets(const EdgeInsets.all(24)),
      decoration: ShapeDecoration(color: background, shape: context.style.shape(AppShape.innerOf(context) + 4)),
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (visual == null) return text;
          if (constraints.maxWidth < 520) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                text,
                SizedBox(height: context.space(18)),
                visual!,
              ],
            );
          }
          return Row(
            children: [
              Expanded(child: text),
              SizedBox(width: context.space(24)),
              visual!,
            ],
          );
        },
      ),
    );
  }
}

class AdminStatusPill extends StatelessWidget {
  const AdminStatusPill(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final normalized = status.toLowerCase().trim();
    final color = adminToneColor(context, adminTone(normalized));
    final label = normalized.isEmpty ? 'unknown' : normalized;
    return Container(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(8, 4, 10, 4)),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: .15),
        shape: context.style.shapeOf(context.corners(999)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          ),
          SizedBox(width: context.space(6)),
          Flexible(
            child: Text(
              context.l10n.dataLoose('${label[0].toUpperCase()}${label.substring(1)}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(color: color, fontSize: context.text.small, fontWeight: context.weight(700)),
            ),
          ),
        ],
      ),
    );
  }
}

/// A round avatar with initials in a colour derived from [name], so the same
/// person always gets the same colour.

/// A large tappable action with an icon badge.
class ActionTile extends StatelessWidget {
  const ActionTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.tone,
  });
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = tone ?? scheme.primary;
    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      shape: context.style.shape(AppShape.innerOf(context) + 4),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(18)),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: .16),
                  shape: context.style.shape(context.corner(16)),
                ),
                child: Icon(icon, color: color),
              ),
              SizedBox(width: context.space(14)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    AdminText(title, style: TextStyle(fontWeight: context.weight(700))),
                    SizedBox(height: context.space(2)),
                    AdminText(
                      subtitle,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
