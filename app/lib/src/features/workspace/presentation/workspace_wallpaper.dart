import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_surfaces.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/widgets/glass_surface.dart';

class WorkspacePanel extends StatelessWidget {
  const WorkspacePanel({required this.child, this.flat = false});
  final Widget child;
  final bool flat;
  @override
  Widget build(BuildContext context) {
    if (flat) {
      return Material(type: MaterialType.transparency, child: child);
    }
    final radius = ThemeChrome.softCardCorners(context, AppShape.card);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: .12),
            blurRadius: 30,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: GlassSurface(
        alpha: AppSurfaces.overlayAlphaOf(context),
        blur: AppSurfaces.blurSigmaOf(context),
        borderRadius: radius,
        child: child,
      ),
    );
  }
}

class WorkspacePatternPainter extends CustomPainter {
  const WorkspacePatternPainter(this.workspace);
  final String workspace;
  @override
  void paint(Canvas canvas, Size size) {
    final seed = workspace.codeUnits.fold(17, (a, b) => a * 31 + b);
    final random = math.Random(seed);
    final primary = [
      const Color(0xFF8B7BFF),
      const Color(0xFF24B8A6),
      const Color(0xFFFF8A5B),
      const Color(0xFF4997FF),
    ][workspace.length % 4];
    for (var i = 0; i < 4; i++) {
      final center = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      final radius = size.shortestSide * (.22 + random.nextDouble() * .28);
      canvas.drawCircle(
        center,
        radius,
        Paint()
          ..shader = RadialGradient(
            colors: [
              primary.withValues(alpha: .065),
              primary.withValues(alpha: 0),
            ],
          ).createShader(Rect.fromCircle(center: center, radius: radius)),
      );
    }
    for (var i = 0; i < 3; i++) {
      final y = size.height * (.12 + random.nextDouble() * .76);
      final path = Path()..moveTo(-40, y);
      path.cubicTo(
        size.width * .22,
        y + random.nextDouble() * 150 - 75,
        size.width * .65,
        y + random.nextDouble() * 180 - 90,
        size.width + 40,
        y + random.nextDouble() * 100 - 50,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = primary.withValues(alpha: .075 - i * .012)
          ..strokeWidth = 1.2 + i * .8
          ..style = PaintingStyle.stroke,
      );
    }
    final nodes = <Offset>[];
    for (
      var i = 0;
      i < math.max(18, (size.width * size.height / 36000).round());
      i++
    ) {
      final point = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      nodes.add(point);
      final radius = 2 + random.nextDouble() * 5;
      canvas.drawCircle(
        point,
        radius,
        Paint()
          ..color = primary.withValues(alpha: .035 + random.nextDouble() * .07),
      );
      if (i > 0 && random.nextDouble() > .38)
        canvas.drawLine(
          nodes[random.nextInt(i)],
          point,
          Paint()
            ..color = primary.withValues(alpha: .035)
            ..strokeWidth = .7,
        );
    }
    for (var i = 0; i < 10; i++) {
      final center = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      final radius = 16 + random.nextDouble() * 52;
      final sides = 3 + random.nextInt(4);
      final rotation = random.nextDouble() * math.pi;
      final path = Path();
      for (var side = 0; side < sides; side++) {
        final angle = rotation + math.pi * 2 * side / sides;
        final point =
            center + Offset(math.cos(angle), math.sin(angle)) * radius;
        if (side == 0) {
          path.moveTo(point.dx, point.dy);
        } else {
          path.lineTo(point.dx, point.dy);
        }
      }
      path.close();
      canvas.drawPath(
        path,
        Paint()
          ..color = primary.withValues(alpha: .018 + random.nextDouble() * .025)
          ..style = PaintingStyle.fill,
      );
      canvas.drawPath(
        path,
        Paint()
          ..color = primary.withValues(alpha: .055)
          ..style = PaintingStyle.stroke
          ..strokeWidth = .8,
      );
    }
  }

  @override
  bool shouldRepaint(covariant WorkspacePatternPainter old) =>
      old.workspace != workspace;
}
