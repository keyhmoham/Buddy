import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/customization/color_codec.dart';
import '../../../design/customization/feature_slots.dart';
import '../../../design/customization/props/props.dart';
import '../../../design/standards/rule.dart';
import '../../../design/theme/pack_switch.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/row_parts.dart';
import 'theme_studio_model.dart';

/// Edits one prop of the theme, in whatever way its kind asks for, and says
/// what the standards allow and why.
class PropEditor extends StatelessWidget {
  const PropEditor({super.key, required this.model, required this.prop});
  final ThemeStudioModel model;
  final Prop<Object?> prop;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final changed = model.changes(prop);
    final (beside, below) = switch (prop) {
      final NumberProp n => (_Value(_number(n)), _NumberEditor(model, n)),
      final FlagProp f => (
        PackSwitch(value: model.style(f), onChanged: (v) => model.set(f, v)),
        null,
      ),
      final ColorProp c => (_ColorWell(model, c), null),
      final ChoiceProp c => (null, _ChoiceEditor(model, c)),
      final OrderProp o => (null, _OrderEditor(model, o)),
    };
    return Padding(
      padding: context.insets(
        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 44),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    prop.label,
                    style: AppRow.titleStyle(context).copyWith(
                      color: changed ? p.accentText : null,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: inLanguage('What is allowed', 'چه چیزی مجاز است'),
                  onPressed: () => showStandard(context, prop),
                  icon: Icon(
                    AppIcons.info,
                    size: context.iconSize(18),
                    color: p.muted,
                  ),
                ),
                if (changed)
                  IconButton(
                    tooltip: context.l10n.reset,
                    onPressed: () => model.reset(prop),
                    icon: Icon(AppIcons.undo2, size: context.iconSize(18)),
                  ),
                ?beside,
              ],
            ),
          ),
          ?below,
        ],
      ),
    );
  }

  String _number(NumberProp n) => numberLabel(n.range, model.style(n));
}

/// A number the way its unit is read.
String numberLabel(RangeRule rule, double v) {
  if (rule.also.contains(v)) return inLanguage('Round', 'گرد');
  String plain(double v, [int digits = 2]) => v == v.roundToDouble()
      ? '${v.round()}'
      : v.toStringAsFixed(digits).replaceFirst(RegExp(r'0+$'), '');
  return appDigits(switch (rule.unit) {
    StandardUnit.percent => '${plain(v * 100, 0)}%',
    StandardUnit.milliseconds => '${plain(v)} ms',
    StandardUnit.ratio => '×${plain(v)}',
    StandardUnit.pixels || StandardUnit.weight || StandardUnit.plain => plain(v),
  });
}

/// What a rule allows, in a few words.
String allowedBy(Prop<Object?> prop) => switch (prop.rule) {
  final RangeRule r => inLanguage(
    'From ${numberLabel(r, r.min)} to ${numberLabel(r, r.max)}'
        '${r.also.isEmpty ? '' : ', or fully round'}',
    'از ${numberLabel(r, r.min)} تا ${numberLabel(r, r.max)}'
        '${r.also.isEmpty ? '' : '، یا کاملاً گرد'}',
  ),
  ColorRule(:final opaque) =>
    opaque
        ? inLanguage(
            'Any colour that nothing shows through',
            'هر رنگی که چیزی از پشتش دیده نشود',
          )
        : inLanguage(
            'Any colour, also one that shows what is behind',
            'هر رنگی، حتی نیمه‌شفاف',
          ),
  ChoiceRule() || FlagRule() => inLanguage(
    'Any of the choices',
    'هر کدام از گزینه‌ها',
  ),
  OrderRule(:final min, :final max) => inLanguage(
    'Any order${max < 99 ? ', $min to $max of them' : ', at least $min'}',
    'هر ترتیبی${max < 99 ? '، بین ${appDigits('$min')} تا ${appDigits('$max')}' : '، دست‌کم ${appDigits('$min')}'}',
  ),
};

/// Says what the standards allow for [prop], why, and where that is written.
Future<void> showStandard(BuildContext context, Prop<Object?> prop) {
  final source = prop.rule.source;
  return showAppDialog<void>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(prop.label),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: context.space(8),
        children: [
          Text(allowedBy(prop)),
          Text(prop.rule.why, textDirection: TextDirection.ltr),
          Text(
            source.title,
            textDirection: TextDirection.ltr,
            style: TextStyle(color: context.palette.muted),
          ),
        ],
      ),
      actions: [
        if (source.url.isNotEmpty)
          TextButton(
            onPressed: () => launchUrl(
              Uri.parse(source.url),
              mode: LaunchMode.externalApplication,
            ),
            child: Text(inLanguage('Read it', 'خواندن متن')),
          ),
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.close),
        ),
      ],
    ),
  );
}

class _Value extends StatelessWidget {
  const _Value(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(
    text,
    style: ThemeChrome.numeric(
      context,
      TextStyle(
        fontSize: context.text.label,
        color: context.palette.secondary,
      ),
    ),
  );
}

class _NumberEditor extends StatelessWidget {
  const _NumberEditor(this.model, this.prop);
  final ThemeStudioModel model;
  final NumberProp prop;

  @override
  Widget build(BuildContext context) {
    final rule = prop.range, value = model.style(prop);
    final special = rule.also.contains(value);
    final step = rule.step;
    final steps = step == null ? null : ((rule.max - rule.min) / step).round();
    return Row(
      children: [
        Expanded(
          child: Slider(
            value: value.clamp(rule.min, rule.max),
            min: rule.min,
            max: rule.max,
            divisions: steps == null || steps > 200 ? null : steps,
            label: numberLabel(rule, value),
            onChanged: (v) => model.set(prop, rule.settle(v)!),
          ),
        ),
        for (final n in rule.also)
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 8)),
            child: ChoiceChip(
              label: Text(numberLabel(rule, n)),
              selected: special && value == n,
              onSelected: (on) => model.set(prop, on ? n : rule.max),
            ),
          ),
      ],
    );
  }
}

class _ChoiceEditor<E extends Enum> extends StatelessWidget {
  const _ChoiceEditor(this.model, this.prop);
  final ThemeStudioModel model;
  final ChoiceProp<E> prop;

  @override
  Widget build(BuildContext context) {
    final value = model.style<Object?>(prop);
    return Wrap(
      spacing: context.space(8),
      runSpacing: context.space(4),
      children: [
        for (final v in prop.values)
          ChoiceChip(
            label: Text(prop.nameOf(v)),
            selected: v == value,
            onSelected: (_) => model.set<Object?>(prop, v),
          ),
      ],
    );
  }
}

/// The colour as it is used now, with a dot when the theme did not choose it
/// itself.
class _ColorWell extends StatelessWidget {
  const _ColorWell(this.model, this.prop);
  final ThemeStudioModel model;
  final ColorProp prop;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final color = model.style(prop) ?? model.style.palette.accent;
    return Semantics(
      button: true,
      label: prop.label,
      value: colorToHex(color),
      child: InkWell(
        onTap: () async {
          final picked = await _pickColor(context, prop, color);
          if (picked != null) model.set(prop, picked);
        },
        customBorder: context.style.shape(context.corner(12)),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(6)),
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: color,
              shape: context.style.shape(
                context.corner(8),
                side: BorderSide(color: p.outline),
              ),
            ),
            child: const SizedBox(width: 44, height: 32),
          ),
        ),
      ),
    );
  }
}

/// Asks for a colour by its code or from a few to start with.
Future<Color?> _pickColor(BuildContext context, ColorProp prop, Color now) =>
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

/// The parts of the app in their order; the ones that may be left out have a
/// switch.
class _OrderEditor extends StatelessWidget {
  const _OrderEditor(this.model, this.prop);
  final ThemeStudioModel model;
  final OrderProp prop;

  @override
  Widget build(BuildContext context) {
    final rule = prop.order, shown = model.style(prop);
    final left = [
      for (final id in rule.known)
        if (!shown.contains(id)) id,
    ];
    void move(int from, int to) {
      final next = [...shown];
      next.insert(to, next.removeAt(from));
      model.set(prop, next);
    }

    return Column(
      children: [
        for (final (i, id) in [...shown, ...left].indexed)
          Row(
            children: [
              Expanded(child: Text(placeName(id))),
              if (i < shown.length) ...[
                IconButton(
                  tooltip: inLanguage('Up', 'بالا'),
                  onPressed: i == 0 ? null : () => move(i, i - 1),
                  icon: const Icon(AppIcons.chevronUp),
                ),
                IconButton(
                  tooltip: inLanguage('Down', 'پایین'),
                  onPressed: i == shown.length - 1 ? null : () => move(i, i + 1),
                  icon: const Icon(AppIcons.chevronDown),
                ),
              ],
              PackSwitch(
                value: i < shown.length,
                onChanged:
                    rule.required.contains(id) ||
                        (i < shown.length && shown.length <= rule.min)
                    ? null
                    : (on) => model.set(prop, [
                        for (final s in shown)
                          if (s != id) s,
                        if (on) id,
                      ]),
              ),
            ],
          ),
      ],
    );
  }
}

/// What a person reads for a place of the app.
String placeName(String slot) => switch (slot) {
  FeatureSlots.homeChats => appL10n.chats,
  FeatureSlots.homeExplore => appL10n.explore,
  FeatureSlots.homeYou => appL10n.you,
  FeatureSlots.settingsAccount => appL10n.account,
  FeatureSlots.settingsPersonal => appL10n.personalise,
  FeatureSlots.settingsAgents => appL10n.agents,
  FeatureSlots.settingsPrivacy => appL10n.privacyData,
  FeatureSlots.settingsAbout => appL10n.aboutBuddy,
  FeatureSlots.profileWallet => appL10n.wallet,
  FeatureSlots.profileSettings => appL10n.settings,
  FeatureSlots.profileDevices => appL10n.devices,
  FeatureSlots.profileDeveloper => appL10n.developerApi,
  FeatureSlots.profileAdmin => appL10n.adminConsole,
  _ => slot,
};
