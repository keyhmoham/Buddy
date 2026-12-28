import 'package:flutter/material.dart';

import '../../design/customization/app_style.dart';
import '../../design/standards/contrast.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';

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
  'reused',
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
  'cancelling',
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
  'interrupted',
  'rolled back',
  'no key',
};

/// The semantic tone of a backend status word.
enum StatusTone { ok, warn, bad, neutral }

StatusTone statusTone(String status) {
  final s = status.toLowerCase().replaceAll('_', ' ').trim();
  if (_ok.contains(s)) return StatusTone.ok;
  if (_warn.contains(s)) return StatusTone.warn;
  if (_bad.contains(s)) return StatusTone.bad;
  return StatusTone.neutral;
}

Color statusColor(BuildContext context, StatusTone tone) => switch (tone) {
  StatusTone.ok => AppColors.successOf(context),
  StatusTone.warn => AppColors.warningOf(context),
  StatusTone.bad => AppColors.dangerOf(context),
  StatusTone.neutral => Theme.of(context).colorScheme.onSurfaceVariant,
};

IconData statusIcon(StatusTone tone) => switch (tone) {
  StatusTone.ok => AppIcons.circleCheck,
  StatusTone.warn => AppIcons.circleAlert,
  StatusTone.bad => AppIcons.circleX,
  StatusTone.neutral => AppIcons.circle,
};

/// How many distinct series colours [chartPalette] gives.
const chartPaletteSize = 6;

/// Categorical colours for chart series, in a fixed order so the same slot
/// always means the same colour on a page. The admin pages chart up to
/// [chartPaletteSize] series side by side, so the palette is the theme's
/// identity accent and distinct roles of its scheme — never a single colour
/// (a pack's identity pool may be just one) and never the same colour twice
/// (a unified pack's secondary is its accent): a missing slot is the accent
/// turned around the colour wheel.
List<Color> chartPalette(BuildContext context) {
  final scheme = Theme.of(context).colorScheme;
  final identity = ThemeRoles.identity(context);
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
  for (var turn = 1; palette.length < chartPaletteSize; turn++) {
    final turned = hsl.withHue((hsl.hue + turn * 360 / chartPaletteSize) % 360).toColor();
    add(readableOn(context.palette.card, turned, 3));
  }
  return palette.take(chartPaletteSize).toList();
}
