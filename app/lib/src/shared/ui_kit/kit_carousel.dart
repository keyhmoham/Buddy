import 'dart:async';

import 'package:flutter/material.dart';

import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/corner_clip.dart';
import 'app_widgets.dart';
import 'charts/viz_canvas.dart';
import 'values.dart';

/// A carousel: slides (the children, or `items: [{image, title, subtitle}]`)
/// that swipe, peek at their neighbours, autoplay and show dots.
/// `change` `{value}`.
class KitCarousel extends StatefulWidget {
  const KitCarousel({super.key, required this.props, required this.children, required this.on});
  final Map<String, dynamic> props;
  final List<Widget> children;
  final KitOn on;

  @override
  State<KitCarousel> createState() => _KitCarouselState();
}

class _KitCarouselState extends State<KitCarousel> {
  late final PageController _pc = PageController(
    viewportFraction: asDouble(widget.props['viewportFraction'], 0.88).clamp(0.3, 1.0),
  );
  Timer? _timer;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    final ms = asInt(widget.props['autoplay'], 0);
    if (ms >= 1000) {
      _timer = Timer.periodic(Duration(milliseconds: ms), (_) {
        if (!mounted || !_pc.hasClients || _count == 0) return;
        _pc.animateToPage(
          (_page + 1) % _count,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOutCubicEmphasized,
        );
      });
    }
  }

  int get _count => widget.children.isNotEmpty
      ? widget.children.length
      : asList(widget.props['items'] ?? widget.props['images']).length;

  @override
  void dispose() {
    _timer?.cancel();
    _pc.dispose();
    super.dispose();
  }

  Widget _item(BuildContext context, Map<String, dynamic> m) {
    final img = asText(m['image'] ?? m['src'] ?? m['url']);
    return Stack(
      fit: StackFit.expand,
      children: [
        if (img.isNotEmpty)
          Image.network(
            img,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) => Container(color: context.surfaceColor(SurfaceRole.inset)),
          )
        else
          Container(color: ThemeRoles.wellFill(context)),
        if (m['title'] != null || m['subtitle'] != null)
          Align(
            alignment: AlignmentDirectional.bottomStart,
            child: Container(
              width: double.infinity,
              padding: context.insets(const EdgeInsets.fromLTRB(20, 40, 20, 18)),
              decoration: const BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Color(0x00000000), Color(0xB0000000)],
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (m['title'] != null)
                    Text(
                      asText(m['title']),
                      style: Theme.of(
                        context,
                      ).textTheme.titleLarge?.copyWith(color: Colors.white, fontWeight: context.weight(700)),
                    ),
                  if (m['subtitle'] != null)
                    Text(
                      asText(m['subtitle']),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(color: Colors.white70),
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final height = asSize(widget.props['height'], 200);
    final items = kitItems(widget.props['items'] ?? widget.props['images'], 'image');
    final n = _count;
    if (n == 0) return SizedBox(height: height);
    return LayoutBuilder(
      builder: (context, box) {
        final w = widthIn(box, 340);
        return SizedBox(
          width: w,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                height: height,
                child: PageView.builder(
                  controller: _pc,
                  itemCount: n,
                  padEnds: _pc.viewportFraction >= 0.95,
                  onPageChanged: (i) {
                    setState(() => _page = i);
                    fire(widget.on, 'change', {'value': i});
                  },
                  itemBuilder: (context, i) => AnimatedPadding(
                    duration: context.motion(300),
                    curve: context.motionCurve,
                    padding: context.insets(EdgeInsets.symmetric(horizontal: 6, vertical: i == _page ? 0 : 10)),
                    child: CornerClip(
                      corners: context.corners(AppShape.inner),
                      child: widget.children.isNotEmpty ? widget.children[i] : _item(context, items[i]),
                    ),
                  ),
                ),
              ),
              if (asBool(widget.props['dots'], true) && n > 1) ...[
                SizedBox(height: context.space(10)),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    for (var i = 0; i < n; i++)
                      AnimatedContainer(
                        duration: context.motion(250),
                        curve: context.motionCurve,
                        width: i == _page ? 20 : 7,
                        height: 7,
                        margin: context.insets(const EdgeInsets.symmetric(horizontal: 3)),
                        decoration: ShapeDecoration(
                          color: i == _page ? s.primary : s.outlineVariant,
                          shape: context.style.shapeOf(context.corners(4)),
                        ),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}
