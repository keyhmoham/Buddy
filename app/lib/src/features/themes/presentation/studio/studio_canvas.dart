import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/theme_pack.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import 'studio_scenes.dart';
import 'theme_studio_model.dart';

/// The app as the theme draws it: light on one side and dark
/// on the other, with a handle between them, or one of the two alone.
class StudioCanvas extends StatelessWidget {
  const StudioCanvas({
    super.key,
    required this.model,
    required this.scene,
    required this.share,
    required this.onShare,
    this.before = false,
  });
  final ThemeStudioModel model;
  final StudioScene scene;

  /// How much of the width the light side has.
  final double share;
  final ValueChanged<double> onShare;

  /// Shows the theme it started from instead.
  final bool before;

  /// A swipe that has reached the end of the picture goes on in the sheet
  /// around it, so the picture is never in the way of the tools.
  bool _passOn(BuildContext context, OverscrollNotification swipe) {
    final around = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (around == null) return false;
    final to = (around.pixels + swipe.overscroll).clamp(around.minScrollExtent, around.maxScrollExtent);
    if (to == around.pixels) return false;
    around.jumpTo(to);
    return true;
  }

  @override
  Widget build(BuildContext context) {
    final ThemePack pack = before ? model.base : model.draft;
    Widget picture(Brightness b) => StudioPicture(
      key: ValueKey(('picture', b)),
      pack: pack,
      brightness: b,
      window: model.scope.window ?? WindowKind.phone,
      scene: scene,
      chosen: before ? null : model.part,
      onPart: (part) => model.part = model.part == part ? null : part,
    );
    final only = model.scope.brightness;
    return Material(
      color: context.palette.page,
      shape: context.style.shape(context.corner(20), side: BorderSide(color: context.palette.outline)),
      clipBehavior: Clip.antiAlias,
      child: LayoutBuilder(
        builder: (context, box) {
          final split = box.maxWidth * share;
          return Stack(
            children: [
              ScrollConfiguration(
                behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
                child: NotificationListener<OverscrollNotification>(
                  onNotification: (n) => _passOn(context, n),
                  child: SingleChildScrollView(
                    primary: false,
                    physics: const ClampingScrollPhysics(),
                    child: ConstrainedBox(
                      constraints: BoxConstraints(minHeight: box.hasBoundedHeight ? box.maxHeight : 0),
                      child: only != null
                          ? picture(only)
                          : Stack(
                              children: [
                                picture(Brightness.light),
                                Positioned.fill(
                                  child: ClipRect(
                                    clipper: _From(split),
                                    child: OverflowBox(
                                      alignment: Alignment.topCenter,
                                      maxHeight: double.infinity,
                                      child: picture(Brightness.dark),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                    ),
                  ),
                ),
              ),
              if (only == null)
                Positioned(
                  left: split - 22,
                  top: 0,
                  bottom: 0,
                  width: 44,
                  child: _Handle(share: share, onMoved: (dx) => onShare((share + dx / box.maxWidth).clamp(0.0, 1.0))),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Only what lies right of [x].
class _From extends CustomClipper<Rect> {
  const _From(this.x);
  final double x;

  @override
  Rect getClip(Size size) => Rect.fromLTRB(x, 0, size.width, size.height);

  @override
  bool shouldReclip(_From old) => old.x != x;
}

/// The line between light and dark. Only its grip takes the finger, so what
/// lies under the line can still be tapped.
class _Handle extends StatelessWidget {
  const _Handle({required this.share, required this.onMoved});
  final double share;
  final ValueChanged<double> onMoved;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Stack(
      alignment: Alignment.bottomCenter,
      children: [
        IgnorePointer(
          child: SizedBox(
            width: 2,
            height: double.infinity,
            child: ColoredBox(color: p.accent),
          ),
        ),
        Semantics(
          slider: true,
          label: inLanguage('Light and dark', 'روشن و تیره'),
          value: appDigits('${(share * 100).round()}%'),
          increasedValue: appDigits('${((share + .1) * 100).round()}%'),
          decreasedValue: appDigits('${((share - .1) * 100).round()}%'),
          onIncrease: () => onMoved(40),
          onDecrease: () => onMoved(-40),
          child: GestureDetector(
            key: const ValueKey('studio-split'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragUpdate: (d) => onMoved(d.delta.dx),
            child: MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: SizedBox.square(
                dimension: 44,
                child: Center(
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: ShapeDecoration(color: p.accent, shape: const CircleBorder()),
                    child: Icon(
                      AppIcons.arrowLeftRight,
                      size: context.iconSize(16),
                      color: p.accent.computeLuminance() > .4 ? Colors.black : Colors.white,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
