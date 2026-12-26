import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_text.dart';
import '../theme/app_theme.dart';
import '../tokens/buddy_tokens.dart';
import '../tokens/design_palette.dart';
import '../theme/theme_chrome.dart';
import '../tokens/theme_roles.dart';
import 'page_parts.dart';
import 'row_parts.dart';

/// The name of a part of a page, a card or a form.
class EyebrowLabel extends StatelessWidget {
  const EyebrowLabel(this.text, {super.key, this.color});

  final String text;
  final Color? color;

  @override
  Widget build(BuildContext context) => Text(
    text,
    maxLines: 1,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: AppText.label,
      height: 1.55,
      fontWeight: FontWeight.w600,
      color: color ?? context.palette.secondary,
    ),
  );
}

/// Tonal icon well for section headers — rounded square, no glow wash.
class SkyIconBadge extends StatelessWidget {
  const SkyIconBadge({
    super.key,
    required this.icon,
    this.size = 46,
    this.iconSize,
    this.accent,
    this.secondary,
  });

  final IconData icon;
  final double size;
  final double? iconSize;
  final Color? accent;
  /// Kept for call-site compatibility; unused (no dual-tone wash).
  final Color? secondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final a = accent ?? scheme.primary;
    final packIcon = BuddyTokens.maybeOf(context)?.language.iconSize;
    return Container(
      width: size,
      height: size,
      decoration: context.iconWellDecoration(accent: a, size: size),
      child: Icon(
        icon,
        size: iconSize ?? packIcon ?? (size * .48),
        color: a,
      ),
    );
  }
}

/// The top of a panel: its name, a line on what it is for, and its buttons.
class SkySectionHeader extends StatelessWidget {
  const SkySectionHeader({
    super.key,
    required this.title,
    this.subtitle,
    this.icon,
    this.eyebrow,
    this.actions = const [],
    this.dense = false,
    this.onClose,
  });

  final String title;
  final String? subtitle;
  final IconData? icon;
  final String? eyebrow;
  final List<Widget> actions;
  final bool dense;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) {
    final text = subtitle ?? '';
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (eyebrow != null) EyebrowLabel(eyebrow!),
              Semantics(
                header: true,
                child: Text(
                  title,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(
                    context,
                  ).textTheme.titleLarge?.copyWith(color: context.palette.ink),
                ),
              ),
              if (text.isNotEmpty)
                Text(
                  text,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
            ],
          ),
        ),
        for (final a in actions) ...[const SizedBox(width: 4), a],
        if (onClose != null) ...[
          const SizedBox(width: 4),
          RoundAction(
            icon: AppIcons.close,
            tooltip: context.l10n.close,
            onPressed: onClose,
          ),
        ],
      ],
    );
  }
}

/// Light stagger — short translate only (no bounce / scale), frost-safe.
class StaggerIn extends StatelessWidget {
  const StaggerIn({
    super.key,
    required this.index,
    required this.child,
    this.reduceMotion,
  });

  final int index;
  final Widget child;
  final bool? reduceMotion;

  @override
  Widget build(BuildContext context) {
    final reduce = reduceMotion ??
        (MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    if (reduce) return child;
    final delay = math.min(index, 6) * 28;
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: 1),
      duration: Duration(milliseconds: 280 + delay),
      curve: Curves.easeOutCubic,
      builder: (context, t, child) {
        return Transform.translate(
          offset: Offset(0, (1 - t) * 8),
          child: child,
        );
      },
      child: child,
    );
  }
}

/// Name-hashed accent from the portal palette (primary / tertiary / cyan / …).
Color portalAccentFor(
  String name,
  ColorScheme scheme, [
  BuildContext? context,
]) {
  if (context != null) {
    return ThemeRoles.identity(context, name);
  }
  return scheme.primary;
}

/// Compact meta chip — tonal fill, no border glow.
/// A small tag: a state, a kind, a count.
class SoftMetaChip extends StatelessWidget {
  const SoftMetaChip({
    super.key,
    required this.label,
    this.icon,
    this.accent,
  });

  final String label;
  final IconData? icon;
  final Color? accent;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final fill = accent == null
        ? p.soft
        : Color.alphaBlend(accent!.withValues(alpha: .14), p.card);
    final ink = accent == null
        ? p.onSoft
        : AppTheme.readableOn(fill, accent!, 4.5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 1),
      decoration: ShapeDecoration(color: fill, shape: const StadiumBorder()),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 12, color: ink),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              context.l10n.dataLoose(label),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppText.small,
                height: 1.5,
                fontWeight: FontWeight.w600,
                color: ink,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
