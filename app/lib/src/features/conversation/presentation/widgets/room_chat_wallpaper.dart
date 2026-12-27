import 'dart:math' as math;
import 'package:flutter/material.dart';

class ChatPatternPainter extends CustomPainter {
  const ChatPatternPainter(this.color, this.room);
  final Color color;
  final String room;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: .075),
            Colors.transparent,
            color.withValues(alpha: .035),
          ],
        ).createShader(Offset.zero & size),
    );
    final seed = room.codeUnits.fold(29, (a, b) => a * 37 + b);
    final random = math.Random(seed);
    final count = math.max(18, (size.width * size.height / 12500).round());
    for (var i = 0; i < count; i++) {
      final center = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      final scale = 7 + random.nextDouble() * 15;
      final paint = Paint()
        ..color = color.withValues(alpha: .035 + random.nextDouble() * .055)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7 + random.nextDouble();
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(random.nextDouble() * math.pi * 2);
      switch (i % 5) {
        case 0:
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: scale),
            0,
            math.pi * 1.45,
            false,
            paint,
          );
          canvas.drawCircle(Offset(scale * .8, scale * .5), 2, paint);
          break;
        case 1:
          canvas.drawLine(
            Offset(-scale, scale * .5),
            Offset(scale, -scale * .5),
            paint,
          );
          for (var x = -1; x <= 1; x++) {
            canvas.drawCircle(
              Offset(x * scale * .65, x.isEven ? -2 : 4),
              2.2,
              paint,
            );
          }
          break;
        case 2:
          final path = Path()
            ..moveTo(0, -scale)
            ..lineTo(scale, 0)
            ..lineTo(0, scale)
            ..lineTo(-scale, 0)
            ..close();
          canvas.drawPath(path, paint);
          break;
        case 3:
          for (var bar = 0; bar < 3; bar++) {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  -scale + bar * scale * .7,
                  -scale * (.3 + random.nextDouble() * .5),
                  scale * .25,
                  scale * (1 + random.nextDouble()),
                ),
                const Radius.circular(2),
              ),
              paint,
            );
          }
          break;
        default:
          canvas.drawCircle(Offset.zero, scale, paint);
          canvas.drawCircle(Offset.zero, scale * .35, paint);
          break;
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant ChatPatternPainter old) =>
      old.color != color || old.room != room;
}
