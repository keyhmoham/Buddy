import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/theme_palette.dart';
import '../tokens/app_icons.dart';
import '../theme/style_context.dart';

/// The accents to choose from, as many in a line as fit and each line in the
/// same places.
class AccentGrid extends StatelessWidget {
  const AccentGrid({
    super.key,
    required this.options,
    required this.chosen,
    required this.onChosen,
  });
  final List<ThemePaletteOption> options;

  /// The id of the one in use; null when it is none of them.
  final String? chosen;
  final ValueChanged<ThemePaletteOption> onChosen;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final perLine = math.min(
        options.length,
        ((box.maxWidth + 8) / 52).floor().clamp(1, 9),
      );
      return Wrap(
        spacing: perLine < 2
            ? 0
            : (box.maxWidth - perLine * 44) / (perLine - 1) - .01,
        runSpacing: context.space(12),
        children: [
          for (final option in options)
            AccentChoice(
              color: option.forBrightness(Theme.of(context).brightness).accent,
              label: context.l10n.dataLoose(option.label),
              selected: chosen == option.id,
              onTap: () => onChosen(option),
            ),
        ],
      );
    },
  );
}

/// One accent as a round swatch; the one in use has a tick.
class AccentChoice extends StatelessWidget {
  const AccentChoice({
    super.key,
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
