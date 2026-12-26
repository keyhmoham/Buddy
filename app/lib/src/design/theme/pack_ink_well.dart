import 'package:flutter/material.dart';
import '../tokens/buddy_tokens.dart';
import '../tokens/control_recipe.dart';
import 'theme_chrome.dart';

/// Pack-aware tap target — shape, splash, highlight, optional press scale.
class PackInkWell extends StatefulWidget {
  const PackInkWell({
    super.key,
    required this.child,
    this.onTap,
    this.slot = 'card',
    this.accent,
    this.shape,
  });

  final Widget child;
  final VoidCallback? onTap;
  final String slot;
  final Color? accent;
  final ShapeBorder? shape;

  @override
  State<PackInkWell> createState() => _PackInkWellState();
}

class _PackInkWellState extends State<PackInkWell> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final tokens = BuddyTokens.maybeOf(context);
    final recipe = tokens?.control(widget.slot);
    final ink = recipe?.ink ??
        tokens?.language.interaction.ink ??
        InkKind.ripple;
    final scale = tokens?.language.interaction.pressScale ?? 1.0;
    final shape = widget.shape ??
        ThemeChrome.shapeOf(
          context,
          slot: widget.slot,
          sideColor: null,
          borderWidth: 0,
        );
    Widget child = Material(
      type: MaterialType.transparency,
      clipBehavior: Clip.antiAlias,
      shape: shape,
      child: InkWell(
        onTap: widget.onTap,
        onHighlightChanged: scale != 1
            ? (v) => setState(() => _pressed = v)
            : null,
        customBorder: shape,
        splashFactory: ThemeChrome.splashFactory(context, ink: ink),
        highlightColor:
            ThemeChrome.pressHighlight(context, accent: widget.accent, ink: ink),
        splashColor:
            ThemeChrome.pressSplash(context, accent: widget.accent, ink: ink),
        child: widget.child,
      ),
    );
    if (scale != 1) {
      child = AnimatedScale(
        scale: _pressed ? scale : 1,
        duration: const Duration(milliseconds: 90),
        curve: Curves.easeOut,
        child: child,
      );
    }
    return child;
  }
}
