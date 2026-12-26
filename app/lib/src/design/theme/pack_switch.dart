import 'package:flutter/material.dart';
import '../tokens/app_icons.dart';
import '../tokens/buddy_tokens.dart';
import '../tokens/design_palette.dart';
import '../tokens/control_recipe.dart';
import 'theme_chrome.dart';

/// Pack-styled switch — Material [Switch] for stadium/rounded languages,
/// rectangular hard-edged control for sharp / cut packs (neo-brutal, etc.).
class PackSwitch extends StatelessWidget {
  const PackSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.showIcons = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool showIcons;

  @override
  Widget build(BuildContext context) {
    final tokens = BuddyTokens.maybeOf(context);
    final toggle = tokens?.control('toggle');
    final sharp = toggle?.shape == ShapeKind.sharp ||
        toggle?.shape == ShapeKind.cut;
    if (sharp && toggle != null) {
      return _PackSharpSwitch(
        value: value,
        onChanged: onChanged,
        recipe: toggle,
        showIcons: showIcons,
      );
    }
    final p = context.palette;
    final on = onChanged != null;
    return Semantics(
      toggled: value,
      enabled: on,
      onTap: on ? () => onChanged!(!value) : null,
      child: MouseRegion(
        cursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? () => onChanged!(!value) : null,
          child: Opacity(
            opacity: on ? 1 : .5,
            // Drawn 28 high, and 44 to the finger.
            child: SizedBox(
              width: 48,
              height: 44,
              child: Center(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  height: 28,
                  padding: const EdgeInsets.all(3),
                  alignment: value
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  decoration: BoxDecoration(
                    color: value ? p.accent : p.switchOff,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const SizedBox.square(
                    dimension: 22,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        shape: BoxShape.circle,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PackSharpSwitch extends StatelessWidget {
  const _PackSharpSwitch({
    required this.value,
    required this.onChanged,
    required this.recipe,
    required this.showIcons,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final ControlRecipe recipe;
  final bool showIcons;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final h = (recipe.minHeight ?? 28).clamp(22.0, 36.0);
    final w = h * 1.85;
    final thumb = h - 8;
    final trackColor = value
        ? scheme.primary
        : scheme.surfaceContainerHighest;
    final thumbColor = value ? scheme.onPrimary : scheme.onSurfaceVariant;
    final shape = ThemeChrome.outlinedBorder(
      recipe,
      sideColor: value ? scheme.primary : scheme.outline,
      borderWidth: recipe.borderWidth > 0 ? recipe.borderWidth : 2,
    );
    final thumbShape = ThemeChrome.outlinedBorder(
      recipe.copyWith(
        radius: recipe.shape == ShapeKind.cut
            ? recipe.radius.clamp(0, 8)
            : 0,
        borderWidth: 0,
      ),
    );
    return Semantics(
      toggled: value,
      enabled: onChanged != null,
      child: GestureDetector(
        onTap: onChanged == null ? null : () => onChanged!(!value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          curve: Curves.easeOutCubic,
          width: w,
          height: h,
          padding: const EdgeInsets.all(3),
          decoration: ShapeDecoration(color: trackColor, shape: shape),
          child: AnimatedAlign(
            duration: const Duration(milliseconds: 160),
            curve: Curves.easeOutCubic,
            alignment: value ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: Container(
              width: thumb,
              height: thumb,
              alignment: Alignment.center,
              decoration: ShapeDecoration(
                color: thumbColor,
                shape: thumbShape,
                shadows: recipe.elevation > 0
                    ? BuddyTokens.maybeOf(context)
                        ?.language.shadow
                        .resolve(scheme, accent: scheme.primary)
                    : null,
              ),
              child: showIcons
                  ? Icon(
                      value ? AppIcons.check : AppIcons.close,
                      size: thumb * .55,
                      color: value ? scheme.primary : scheme.surface,
                    )
                  : null,
            ),
          ),
        ),
      ),
    );
  }
}
