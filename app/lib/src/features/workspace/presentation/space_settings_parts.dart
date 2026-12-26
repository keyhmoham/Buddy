import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/mini_tag.dart';
import '../../../design/widgets/app_menu.dart';

class SpaceSettingsGroup extends StatelessWidget {
  const SpaceSettingsGroup({
    required this.label,
    required this.children,
    this.footer,
    this.empty,
  });

  final String label;
  final List<Widget> children;
  final String? footer;

  /// Shown above the rows when the list has no entries yet.
  final String? empty;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(top: 18),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
            padding: const EdgeInsetsDirectional.only(start: 6, bottom: 6),
            child: Text(label, style: SectionTitle.styleOf(context))),
        GlassSurface(
          borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
          child: Column(children: [
            if (empty != null)
              Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
                  child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      child: Text(empty!,
                          style: TextStyle(
                              fontSize: AppText.small, color: colors.onSurfaceVariant)))),
            for (var i = 0; i < children.length; i++) ...[
              if (i > 0)
                Divider(
                    height: 1,
                    indent: 56,
                    color: colors.outlineVariant.withValues(alpha: .6)),
              children[i],
            ],
          ]),
        ),
        if (footer != null)
          Padding(
              padding: const EdgeInsetsDirectional.only(start: 6, top: 6),
              child: Text(footer!,
                  style:
                      TextStyle(fontSize: AppText.small, color: colors.onSurfaceVariant))),
      ]),
    );
  }
}

/// One line of a [SpaceSettingsGroup]: a small icon well, title, optional subtitle and a
/// trailing widget; tappable when [onTap] is given.
class SpaceSettingsRow extends StatelessWidget {
  const SpaceSettingsRow({
    required this.title,
    this.icon,
    this.leading,
    this.subtitle,
    this.trailing,
    this.onTap,
    this.accent = false,
  });

  final String title;
  final IconData? icon;
  final Widget? leading;
  final String? subtitle;
  final Widget? trailing;
  final VoidCallback? onTap;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final lead = leading ??
        Container(
          width: 32,
          height: 32,
          decoration: ShapeDecoration(
              color: ThemeRoles.wellFill(context),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12))),
          child: Icon(icon, size: 18, color: ThemeRoles.wellInk(context)),
        );
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(children: [
          lead,
          const SizedBox(width: 12),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: TextStyle(
                        fontSize: AppText.body,
                        fontWeight: accent ? FontWeight.w700 : FontWeight.w700,
                        color: accent ? colors.primary : null)),
                if (subtitle != null)
                  Padding(
                      padding: const EdgeInsets.only(top: 2),
                      child: Text(subtitle!,
                          style: TextStyle(
                              fontSize: AppText.small,
                              height: 1.3,
                              color: colors.onSurfaceVariant))),
              ])),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ]),
      ),
    );
  }
}

/// The workspace's counts in one compact strip.
class StatsStrip extends StatelessWidget {
  const StatsStrip({required this.items});

  final List<(String, int)> items;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration:
          context.surfaceDecoration(SurfaceRole.card, radius: AppShape.inner),
      child: Row(children: [
        for (final (label, value) in items)
          Expanded(
              child: Column(children: [
            Text('$value',
                style: const TextStyle(
                    fontSize: AppText.heading, letterSpacing: -.4, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w600,
                    color: colors.onSurfaceVariant)),
          ])),
      ]),
    );
  }
}

class MemberTile extends StatelessWidget {
  const MemberTile({
    required this.member,
    required this.isMe,
    required this.isOwner,
    required this.canManage,
    required this.onRole,
    required this.onRemove,
  });

  final Map<String, dynamic> member;
  final bool isMe;
  final bool isOwner;
  final bool canManage;
  final ValueChanged<String> onRole;
  final VoidCallback onRemove;

  String get _handle => member['handle'] as String? ?? 'user';
  String get _role => member['role'] as String? ?? 'member';

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final roleColor = switch (_role) {
      'owner' => AppColors.cyanOf(context),
      'admin' => AppColors.warningOf(context),
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };
    return SpaceSettingsRow(
      leading: AppAvatar(_handle.isEmpty ? '?' : _handle[0].toUpperCase(),
          color: colors.primary,
          radius: 16,
          avatar: '${member['avatar'] ?? ''}',
          identity: '${member['id'] ?? member['account_id'] ?? ''}'),
      title: '@$_handle',
      subtitle: null,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (isMe) ...[
          MiniTag(context.l10n.you, AppColors.primaryOf(context)),
          const SizedBox(width: 6),
        ],
        MiniTag(
            switch (_role) {
              'owner' => context.l10n.owner,
              'admin' => context.l10n.admin,
              'member' => context.l10n.member,
              _ => _role,
            },
            roleColor),
        if (canManage && !isOwner && !isMe)
          AppPopupMenuButton<String>(
            tooltip: context.l10n.manageMember,
            onSelected: (value) {
              if (value == 'remove') {
                onRemove();
              } else {
                onRole(value);
              }
            },
            itemBuilder: (_) => [
              PopupMenuItem(
                  value: 'member', child: Text(context.l10n.setAsMember)),
              PopupMenuItem(
                  value: 'admin', child: Text(context.l10n.setAsAdmin)),
              PopupMenuItem(
                  value: 'guest', child: Text(context.l10n.setAsGuest)),
              const PopupMenuDivider(),
              PopupMenuItem(
                value: 'remove',
                child: Text(context.l10n.removeFromWorkspace,
                    style: TextStyle(color: AppColors.dangerOf(context))),
              ),
            ],
          ),
      ]),
    );
  }
}
