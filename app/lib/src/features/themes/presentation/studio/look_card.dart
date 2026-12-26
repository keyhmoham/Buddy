import 'package:flutter/material.dart';

import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/props/props.dart';
import '../../../../design/customization/theme_pack.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/theme/shapes.dart';

/// Look cards, as many beside each other as fit.
class LookGrid extends StatelessWidget {
  const LookGrid({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, box) {
      final gap = context.space(8);
      final perLine = (box.maxWidth / 112).floor().clamp(2, 6);
      final width = (box.maxWidth - gap * (perLine - 1)) / perLine - .01;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}

/// A theme as a small sketch of itself: a page, a card with a face and two
/// lines, a message and a button, each with its own corners, edges and
/// colours.
class LookCard extends StatelessWidget {
  const LookCard({
    super.key,
    required this.pack,
    required this.brightness,
    required this.label,
    required this.chosen,
    required this.onTap,
  });
  final ThemePack pack;
  final Brightness brightness;
  final String label;
  final bool chosen;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: chosen,
      label: label,
      excludeSemantics: true,
      child: Material(
        color: p.card,
        shape: context.style.shape(
          context.corner(16),
          side: BorderSide(color: chosen ? p.accent : p.outline, width: chosen ? 2 : 1),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Column(
            children: [
              SizedBox(
                height: 84,
                width: double.infinity,
                child: _Sketch(ThemeResolver.resolve(pack, brightness)),
              ),
              Padding(
                padding: context.insets(const EdgeInsets.all(8)),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.label,
                    fontWeight: context.weight(600),
                    color: p.ink,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Sketch extends StatelessWidget {
  const _Sketch(this.style);
  final AppStyle style;

  /// Everything is drawn at half its size.
  static const _scale = .5;

  @override
  Widget build(BuildContext context) {
    final p = style.palette;
    Widget box(
      double width,
      double height,
      Color color, {
      NumberProp? corner,
      NumberProp? line,
      Widget? child,
    }) => Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: color,
        shape: style.shape(
          corner == null ? height / 2 : style(corner) * _scale,
          side: line == null || style(line) == 0
              ? BorderSide.none
              : BorderSide(color: p.outline, width: style(line) * .7),
        ),
      ),
      child: child,
    );
    final gap = SizedBox(height: 6 * style(SpaceProps.scale));
    return ColoredBox(
      color: p.page,
      child: Padding(
        padding: context.insets(const EdgeInsets.all(8)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            box(
              double.infinity,
              28,
              p.card,
              corner: ShapeProps.inner,
              line: ShapeProps.cardLine,
              child: Row(
                children: [
                  SizedBox(width: context.space(6)),
                  Container(
                    width: 16,
                    height: 16,
                    decoration: ShapeDecoration(
                      color: p.accent,
                      shape: style.shape(style(ShapeProps.avatar) * 16),
                    ),
                  ),
                  SizedBox(width: context.space(6)),
                  Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    spacing: 4,
                    children: [
                      box(28, 3.0 + style(TextProps.strongWeight) / 400, p.ink),
                      box(18, 3, p.muted),
                    ],
                  ),
                ],
              ),
            ),
            gap,
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: box(34, 12, p.bubbleOut, corner: ShapeProps.bubble),
            ),
            const Spacer(),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: box(
                38,
                14,
                p.unread,
                corner: ShapeProps.button,
                line: ShapeProps.buttonLine,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
