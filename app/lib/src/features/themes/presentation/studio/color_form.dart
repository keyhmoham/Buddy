import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/customization/color_codec.dart';
import '../../../../design/customization/prop.dart';
import '../../../../design/customization/props/shape_props.dart';
import '../../../../design/standards/rule.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_text_field.dart';

/// Asks for a colour by its code or from a few to start with.
Future<Color?> pickColor(BuildContext context, ColorProp prop, Color now) =>
    showAppForm<Color>(context, _ColorForm(prop: prop, now: now), maxWidth: 440);

class _ColorForm extends StatefulWidget {
  const _ColorForm({required this.prop, required this.now});
  final ColorProp prop;
  final Color now;

  @override
  State<_ColorForm> createState() => _ColorFormState();
}

class _ColorFormState extends State<_ColorForm> {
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
    Widget slide(String en, String fa, double v, double max, HSVColor Function(double) to) => Row(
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
    return AppFormFrame(
      title: widget.prop.label,
      submit: context.l10n.apply,
      onSubmit: () => Navigator.pop(context, color),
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
        Column(
          children: [
            slide('Hue', 'رنگ', _color.hue, 360, _color.withHue),
            slide('Strength', 'غلظت', _color.saturation, 1, _color.withSaturation),
            slide('Brightness', 'روشنایی', _color.value, 1, _color.withValue),
            if (clear) slide('Opacity', 'پوشانندگی', _color.alpha, 1, _color.withAlpha),
          ],
        ),
        AppTextField(
          controller: _hex,
          label: context.l10n.hexColour,
          hint: '#RRGGBB',
          code: true,
          onChanged: (raw) {
            if (ColorRule.parseHex(raw) case final c?) setState(() => _color = HSVColor.fromColor(c));
          },
        ),
      ],
    );
  }
}
