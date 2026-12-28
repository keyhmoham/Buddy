import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../customization/props/shape_props.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';

/// One of a few words in a row: something to choose, to do, or to take away.
/// It is 34 high and 44 to a finger, so a [Wrap] of them needs no space
/// between its lines ([AppChips] is one).
class AppChip extends StatelessWidget {
  const AppChip({super.key, required this.label, this.icon, this.selected = false, this.onTap, this.onRemove});

  final String label;
  final IconData? icon;
  final bool selected;
  final VoidCallback? onTap;

  /// Shows a cross at the end.
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final outlined = context.style(ShapeProps.chipLine) > 0;
    final ink = selected
        ? p.onSoft
        : onTap == null && onRemove == null
        ? p.secondary
        : p.ink;
    final chip = SizedBox(
      height: 44,
      child: Center(
        widthFactor: 1,
        child: Container(
          constraints: const BoxConstraints(minHeight: 34, minWidth: 44),
          padding: context.insetsDirectional(
            EdgeInsetsDirectional.only(start: icon == null ? 12 : 10, end: onRemove == null ? 12 : 2),
          ),
          decoration: ShapeDecoration(
            color: selected
                ? p.soft
                : outlined
                ? null
                : p.ask,
            shape: context.style.shape(
              context.style(ShapeProps.chip),
              side: context.style.line(ShapeProps.chipLine, color: selected ? p.soft : p.outline),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[
                Icon(icon, size: context.iconSize(16), color: ink),
                SizedBox(width: context.space(6)),
              ],
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: selected ? context.weight(700) : FontWeight.w400,
                    color: ink,
                  ),
                ),
              ),
              if (onRemove != null)
                Semantics(
                  button: true,
                  label: context.l10n.remove,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: onRemove,
                    child: SizedBox.square(
                      dimension: 32,
                      child: Icon(AppIcons.close, size: context.iconSize(14), color: p.muted),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    if (onTap == null) return chip;
    return Semantics(
      button: true,
      selected: selected,
      child: GestureDetector(behavior: HitTestBehavior.opaque, onTap: onTap, child: chip),
    );
  }
}

/// [AppChip]s on as many lines as they need.
class AppChips extends StatelessWidget {
  const AppChips({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Wrap(spacing: context.space(8), children: children);
}
