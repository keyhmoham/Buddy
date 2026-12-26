import 'package:flutter/material.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';

/// Building blocks of the admin console, drawn in the Material 3 Expressive
/// style: tonal surfaces instead of outlines, generous corner radii, bold
/// display numbers and charts that ease in when their data arrives.

const _ok = {
  'approved',
  'credited',
  'paid',
  'healthy',
  'running',
  'ready',
  'live',
  'started',
  'awake',
  'ok',
  'listed',
  'loaded',
  'initialized',
  'active',
  'done',
  'completed',
  'succeeded',
};

const _warn = {
  'pending',
  'queued',
  'installing',
  'provisioning',
  'waiting',
  'working',
  'warn',
  'sandbox',
  'asleep',
  'needs setup',
  'review',
};

const _bad = {
  'denied',
  'failed',
  'rejected',
  'reversed',
  'error',
  'fail',
  'disabled',
  'unreachable',
};

/// The semantic tone of a backend status word.
enum AdminTone { ok, warn, bad, neutral }

AdminTone adminTone(String status) {
  final s = status.toLowerCase().trim();
  if (_ok.contains(s)) return AdminTone.ok;
  if (_warn.contains(s)) return AdminTone.warn;
  if (_bad.contains(s)) return AdminTone.bad;
  return AdminTone.neutral;
}

Color adminToneColor(BuildContext context, AdminTone tone) => switch (tone) {
      AdminTone.ok => AppColors.successOf(context),
      AdminTone.warn => AppColors.warningOf(context),
      AdminTone.bad => AppColors.dangerOf(context),
      AdminTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
    };

IconData adminToneIcon(AdminTone tone) => switch (tone) {
      AdminTone.ok => AppIcons.circleCheck,
      AdminTone.warn => AppIcons.circleAlert,
      AdminTone.bad => AppIcons.circleX,
      AdminTone.neutral => AppIcons.circle,
    };

/// How many distinct series colours [adminPalette] gives.
const adminPaletteSize = 6;

/// Categorical colours for chart series, in a fixed order so the same slot
/// always means the same colour on a page. The admin pages chart up to
/// [adminPaletteSize] series side by side, so the palette is the theme's
/// identity accent and distinct roles of its scheme — never a single colour
/// (a pack's identity pool may be just one) and never the same colour twice
/// (a unified pack's secondary is its accent): a missing slot is the accent
/// turned around the colour wheel.
List<Color> adminPalette(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final identity = ThemeRoles.identity(context, 'admin');
  final palette = <Color>[];
  void add(Color c) {
    if (!palette.contains(c)) palette.add(c);
  }

  for (final c in [
    identity,
    scheme.tertiary,
    scheme.secondary,
    AppColors.successOf(context),
    AppColors.warningOf(context),
    AppColors.dangerOf(context),
  ]) {
    add(c);
  }
  final hsl = HSLColor.fromColor(identity);
  for (var turn = 1; palette.length < adminPaletteSize; turn++) {
    add(hsl.withHue((hsl.hue + turn * 360 / adminPaletteSize) % 360).toColor());
  }
  return palette.take(adminPaletteSize).toList();
}
