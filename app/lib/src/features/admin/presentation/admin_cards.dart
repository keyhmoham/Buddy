import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../design/widgets/glass_surface.dart';
import 'admin_tone.dart';
import '../../../design/widgets/halo_avatar.dart';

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
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (icon != null) ...[
            Container(
              width: 36,
              height: 36,
              decoration: ShapeDecoration(
                color: accent.withValues(alpha: .16),
                shape: RoundedRectangleBorder(
                    borderRadius: AppShape.borderRadius(context, 12)),
              ),
              child: Icon(icon, size: 19, color: accent),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Text(context.l10n.dataLoose(label),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: AppText.label,
                    fontWeight: FontWeight.w600,
                    color: scheme.onSurfaceVariant)),
          ),
          if (onTap != null)
            Icon(AppIcons.arrowUpRight,
                size: 17, color: scheme.onSurfaceVariant),
        ]),
        const SizedBox(height: 12),
        // Live values cross-fade in place instead of re-rendering the card.
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
                position: Tween(begin: const Offset(0, .25), end: Offset.zero)
                    .animate(CurvedAnimation(
                        parent: animation, curve: Curves.easeOutCubic)),
                child: child),
          ),
          layoutBuilder: (current, previous) => Stack(
              alignment: AlignmentDirectional.centerStart,
              children: [...previous, if (current != null) current]),
          child: Text(context.l10n.dataLoose(value),
              key: ValueKey(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  fontSize: 30,
                  height: 1.05,
                  letterSpacing: -.6,
                  color: tone ?? scheme.onSurface,
                  fontWeight: FontWeight.w700)),
        ),
        if (progress != null) ...[
          const SizedBox(height: 12),
          AppMeter(value: progress!, color: accent),
        ],
        if (hint != null) ...[
          const SizedBox(height: 8),
          Text(context.l10n.dataLoose(hint!),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  height: 1.3, fontSize: AppText.small, color: scheme.onSurfaceVariant)),
        ],
        if (footer != null) ...[const SizedBox(height: 12), footer!],
      ]),
    );
    return GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)+ 4),
      onTap: onTap,
      child: body,
    );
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
    this.padding = const EdgeInsets.all(18),
  });

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final IconData? icon;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Glass Material so list tiles inside the card paint ink on the frost.
    return GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(20, 18, 14, 0),
          child: Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
            if (icon != null) ...[
              Icon(icon, size: 20, color: scheme.primary),
              const SizedBox(width: 10),
            ],
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(context.l10n.dataLoose(title),
                        style: TextStyle(
                            color: scheme.onSurface,
                            fontSize: AppText.lead,
                            fontWeight: FontWeight.w700,
                            letterSpacing: -.1)),
                    if (subtitle != null) ...[
                      const SizedBox(height: 3),
                      Text(context.l10n.dataLoose(subtitle!),
                          style: TextStyle(
                              color: scheme.onSurfaceVariant,
                              fontSize: AppText.small,
                              height: 1.3)),
                    ],
                  ]),
            ),
            if (trailing != null) trailing!,
          ]),
        ),
        SizedBox(height: trailing == null ? 10 : 4),
        SizedBox(
          width: double.infinity,
          child: Padding(padding: padding, child: child),
        ),
      ]),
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
    final foreground =
        tone == null ? ThemeRoles.selectedInk(context) : scheme.onSurface;
    final text = Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, color: foreground, size: 28),
            const SizedBox(height: 10),
          ],
          Text(context.l10n.dataLoose(title),
              style: TextStyle(
                  color: foreground,
                  fontSize: AppText.title,
                  height: 1.1,
                  letterSpacing: -.5,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Text(context.l10n.dataLoose(message),
              style: TextStyle(
                  color: foreground.withValues(alpha: .82),
                  fontSize: AppText.body,
                  height: 1.35)),
          if (actions.isNotEmpty) ...[
            const SizedBox(height: 16),
            Wrap(spacing: 8, runSpacing: 8, children: actions),
          ],
        ]);
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)+ 4),
      ),
      child: LayoutBuilder(builder: (context, constraints) {
        if (visual == null) return text;
        if (constraints.maxWidth < 520) {
          return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [text, const SizedBox(height: 18), visual!]);
        }
        return Row(children: [
          Expanded(child: text),
          const SizedBox(width: 24),
          visual!,
        ]);
      }),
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
      padding: const EdgeInsetsDirectional.fromSTEB(8, 4, 10, 4),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .15),
          borderRadius: BorderRadius.circular(999)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Container(
            width: 7,
            height: 7,
            decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 6),
        Flexible(
          child: Text(context.l10n.dataLoose('${label[0].toUpperCase()}${label.substring(1)}'),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                  color: color, fontSize: AppText.small, fontWeight: FontWeight.w700)),
        ),
      ]),
    );
  }
}

/// A round avatar with initials in a colour derived from [name], so the same
/// person always gets the same colour.
class AdminAvatar extends StatelessWidget {
  const AdminAvatar(this.name,
      {super.key, this.size = 36, this.icon, this.avatar});
  final String name;
  final double size;
  final IconData? icon;

  /// The picture shown over the initials or [icon], when there is one.
  final String? avatar;

  @override
  Widget build(BuildContext context) {
    final palette = adminPalette(context);
    final clean = name.replaceAll(RegExp(r'[^A-Za-z0-9 ]'), ' ').trim();
    final words = clean.split(RegExp(r'\s+')).where((w) => w.isNotEmpty);
    final initials = words.isEmpty
        ? '?'
        : words.take(2).map((w) => w[0].toUpperCase()).join();
    final color = palette[name.hashCode.abs() % palette.length];
    final corners = context.avatarBorderRadius(size);
    final fallback = AvatarFace(
      size: size,
      borderRadius: corners,
      backgroundColor: color.withValues(alpha: .2),
      child: icon != null
          ? Icon(icon, size: size * .5, color: color)
          : Text(initials,
              style: TextStyle(
                  color: color,
                  fontSize: size * .36,
                  fontWeight: FontWeight.w700)),
    );
    return HaloRing(
      accent: color,
      borderRadius: corners,
      child: AvatarPicture(
        avatar: avatar,
        size: size,
        borderRadius: corners,
        fallback: fallback,
      ),
    );
  }
}
