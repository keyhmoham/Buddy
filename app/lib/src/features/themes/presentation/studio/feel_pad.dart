import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/props/props.dart';
import '../../domain/theme_dial.dart';
import 'theme_studio_model.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/theme/shapes.dart';

/// Two dials under one finger: sharp to round across, dense to airy upwards.
/// The knob itself has the corners it stands for, and the dots mark where the
/// app's own design is.
class FeelPad extends StatelessWidget {
  const FeelPad({super.key, required this.model});
  final ThemeStudioModel model;

  static const _x = ThemeDial.round, _y = ThemeDial.room;
  static const _knob = 44.0;

  void _to(Offset at, Size size, {required bool rtl}) {
    final across = ((at.dx - _knob / 2) / (size.width - _knob)).clamp(0.0, 1.0);
    model.turn({
      _x: _x.settle(rtl ? 1 - across : across),
      _y: _y.settle(
        1 - ((at.dy - _knob / 2) / (size.height - _knob)).clamp(0.0, 1.0),
      ),
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final x = _x.read(model.style), y = _y.read(model.style);
    final words = TextStyle(fontSize: context.text.small, color: p.muted);
    return Container(
      height: 176,
      decoration: ShapeDecoration(
        color: p.field,
        shape: context.style.shape(context.corner(16)),
      ),
      child: LayoutBuilder(
        builder: (context, box) {
          final size = box.biggest;
          Offset place(double x, double y) => Offset(
            (rtl ? 1 - x : x) * (size.width - _knob),
            (1 - y) * (size.height - _knob),
          );
          final at = place(x, y);
          Widget word(Alignment where, String text) => Align(
            alignment: where,
            child: Padding(
              padding: context.insets(const EdgeInsets.all(10)),
              child: Text(text, style: words),
            ),
          );
          return RawGestureDetector(
            key: const ValueKey('feel-pad'),
            // The finger is the pad's from the start: the list it stands in
            // must not scroll away under it.
            gestures: {
              EagerGestureRecognizer:
                  GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(
                    EagerGestureRecognizer.new,
                    (_) {},
                  ),
            },
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (e) => _to(e.localPosition, size, rtl: rtl),
              onPointerMove: (e) => _to(e.localPosition, size, rtl: rtl),
              onPointerUp: (_) => model.settle(),
              onPointerCancel: (_) => model.settle(),
              child: Stack(
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _Lines(
                        rest:
                            place(_x.rest, _y.rest) +
                            const Offset(_knob / 2, _knob / 2),
                        color: p.outline,
                      ),
                    ),
                  ),
                  word(Alignment.topCenter, _y.high),
                  word(Alignment.bottomCenter, _y.low),
                  word(
                    rtl ? Alignment.centerRight : Alignment.centerLeft,
                    _x.low,
                  ),
                  word(
                    rtl ? Alignment.centerLeft : Alignment.centerRight,
                    _x.high,
                  ),
                  Positioned(
                    left: at.dx,
                    top: at.dy,
                    // A screen reader turns the two with the sliders of the
                    // list of props; here it only hears where they stand.
                    child: Semantics(
                      label: '${_x.label}, ${_y.label}',
                      value: appDigits(
                        '${(x * 100).round()}%، ${(y * 100).round()}%',
                      ),
                      child: Container(
                        width: _knob,
                        height: _knob,
                        decoration: ShapeDecoration(
                          color: p.accent,
                          shape: context.style.shape(x * _knob / 2),
                          shadows: context.style.shadow(
                            SurfaceProps.floatShadow,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}

class _Lines extends CustomPainter {
  const _Lines({required this.rest, required this.color});
  final Offset rest;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = color
      ..strokeWidth = 1;
    for (var x = 4.0; x < size.width; x += 8) {
      canvas.drawCircle(Offset(x, rest.dy), .8, line);
    }
    for (var y = 4.0; y < size.height; y += 8) {
      canvas.drawCircle(Offset(rest.dx, y), .8, line);
    }
  }

  @override
  bool shouldRepaint(_Lines old) => old.rest != rest || old.color != color;
}

/// One dial as a slider between its two words.
class DialSlider extends StatelessWidget {
  const DialSlider({super.key, required this.model, required this.dial});
  final ThemeStudioModel model;
  final ThemeDial dial;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final words = TextStyle(fontSize: context.text.small, color: p.muted);
    final value = dial.read(model.style);
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    dial.label,
                    style: TextStyle(
                      fontSize: context.text.body,
                      fontWeight: context.weight(600),
                      color: p.ink,
                    ),
                  ),
                ),
                Text('${dial.low} – ${dial.high}', style: words),
              ],
            ),
          ),
          Slider(
            key: ValueKey(dial),
            value: value,
            semanticFormatterCallback: (v) =>
                '${dial.label} ${appDigits('${(v * 100).round()}%')}',
            onChanged: (v) => model.turn({dial: dial.settle(v)}),
            onChangeEnd: (_) => model.settle(),
          ),
        ],
      ),
    );
  }
}
