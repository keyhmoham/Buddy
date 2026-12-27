import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/color_codec.dart';
import '../../../../design/customization/prop.dart';
import '../../../../design/customization/props/shape_props.dart';
import '../../../../design/standards/rule.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/app_dialog.dart';

/// Asks for a colour by its code or from a few to start with.
Future<Color?> pickColor(BuildContext context, ColorProp prop, Color now) =>
    showAppDialog<Color>(
      context: context,
      builder: (_) => _ColorDialog(prop: prop, now: now),
    );

class _ColorDialog extends StatefulWidget {
  const _ColorDialog({required this.prop, required this.now});
  final ColorProp prop;
  final Color now;

  @override
  State<_ColorDialog> createState() => _ColorDialogState();
}

class _ColorDialogState extends State<_ColorDialog> {
  late HSVColor _color = HSVColor.fromColor(widget.now);
  late final _hex = TextEditingController(text: colorToHex(widget.now));

  @override
  void dispose() {
    _hex.dispose();
    super.dispose();
  }

  void _pick(HSVColor c) => setState(() {
    _color = c;
    _hex.text = colorToHex(c.toColor());
  });

  @override
  Widget build(BuildContext context) {
    final color = _color.toColor();
    final clear = !(widget.prop.rule as ColorRule).opaque;
    Widget slide(String en, String fa, double v, double max, HSVColor Function(double) to) =>
        Row(
          children: [
            SizedBox(width: 80, child: Text(inLanguage(en, fa))),
            Expanded(
              child: Slider(
                value: v.clamp(0, max),
                max: max,
                semanticFormatterCallback: (_) => colorToHex(color),
                onChanged: (v) => _pick(to(v)),
              ),
            ),
          ],
        );
    return AlertDialog(
      title: Text(widget.prop.label),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              height: 56,
              decoration: ShapeDecoration(
                color: color,
                shape: context.style.shape(
                  context.style(ShapeProps.control),
                  side: BorderSide(color: context.palette.outline),
                ),
              ),
            ),
            SizedBox(height: context.space(8)),
            slide('Hue', 'رنگ', _color.hue, 360, _color.withHue),
            slide('Strength', 'غلظت', _color.saturation, 1, _color.withSaturation),
            slide('Brightness', 'روشنایی', _color.value, 1, _color.withValue),
            if (clear) slide('Opacity', 'پوشانندگی', _color.alpha, 1, _color.withAlpha),
            SizedBox(height: context.space(8)),
            TextField(
              controller: _hex,
              textDirection: TextDirection.ltr,
              decoration: InputDecoration(
                labelText: context.l10n.hexColour,
                hintText: '#RRGGBB',
              ),
              onChanged: (raw) {
                if (ColorRule.parseHex(raw) case final c?) {
                  setState(() => _color = HSVColor.fromColor(c));
                }
              },
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, color),
          child: Text(context.l10n.apply),
        ),
      ],
    );
  }
}

