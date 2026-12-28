import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/widgets/page_parts.dart';
import '../customization/app_style.dart';
import '../theme/pack_switch.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/theme_roles.dart';
import '../tokens/theme_surface.dart';
import 'app_chip.dart';
import 'app_text_field.dart';
import 'glass_surface.dart';
import 'row_parts.dart';
import 'segmented_tab_bar.dart';
import 'settings_kit.dart';

export '../tokens/app_shape.dart';

/// Input controls shared across the app. Each one picks a value by tapping
/// (chips, segments, sliders, switches) and keeps typing for what really is
/// free text: names, addresses, secrets.

/// A small heading above a group of controls.
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(this.label, {super.key, this.hint, this.trailing});
  final String label;
  final String? hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 6)),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: SectionTitle.styleOf(context)),
                  if (hint != null) ...[
                    SizedBox(height: context.space(2)),
                    Text(
                      hint!,
                      style: TextStyle(fontSize: context.text.small, height: 1.3, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              SizedBox(width: context.space(8)),
              // Never more than about half the row: long values shrink with
              // an ellipsis instead of overflowing or squeezing the label.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth * .55),
                child: trailing!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// One option of a chip or segment picker.
class AppChoice<T> {
  const AppChoice(this.value, this.label, {this.icon, this.hint});
  final T value;
  final String label;
  final IconData? icon;
  final String? hint;
}

/// Picks one of some options: chips for up to six, and for more a box that
/// shows the chosen one and opens the list.
class AppChoiceField<T> extends StatelessWidget {
  const AppChoiceField({
    super.key,
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.hint,
  });
  final String label;
  final String? hint;
  final List<AppChoice<T>> choices;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = choices.where((c) => c.value == value).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, hint: hint),
        if (choices.length > 6)
          _ChoiceBox<T>(label: label, hint: hint, choices: choices, value: value, onChanged: onChanged)
        else
          AppChips(
            children: [
              for (final choice in choices)
                AppChip(
                  label: context.l10n.dataLoose(choice.label),
                  icon: choice.icon,
                  selected: choice.value == value,
                  onTap: () => onChanged(choice.value),
                ),
            ],
          ),
        if (selected?.hint != null) ...[SizedBox(height: context.space(8)), _ChoiceHint(selected!.hint!)],
      ],
    );
  }
}

/// What the chosen one means, in line with the name of the field.
class _ChoiceHint extends StatelessWidget {
  const _ChoiceHint(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 4)),
    child: Text(text, style: AppRow.subtitleStyle(context)),
  );
}

/// The chosen one of many, in a box like a text field.
class _ChoiceBox<T> extends StatelessWidget {
  const _ChoiceBox({
    required this.label,
    required this.hint,
    required this.choices,
    required this.value,
    required this.onChanged,
  });
  final String label;
  final String? hint;
  final List<AppChoice<T>> choices;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final chosen = choices.where((c) => c.value == value).firstOrNull;
    return Semantics(
      button: true,
      child: InkWell(
        customBorder: context.style.shape(AppShape.controlOf(context)),
        onTap: () async {
          final picked = await showSettingsChoice<T>(context, title: label, hint: hint, choices: choices, value: value);
          if (picked != null) onChanged(picked);
        },
        child: InputDecorator(
          decoration: InputDecoration(
            fillColor: AppTextField.fillOf(context),
            suffixIcon: Icon(AppIcons.chevronDown, size: context.iconSize(20), color: p.muted),
          ),
          child: Text(
            chosen == null ? context.l10n.choose : context.l10n.dataLoose(chosen.label),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: context.text.body, color: chosen == null ? p.muted : p.ink),
          ),
        ),
      ),
    );
  }
}

/// Pick one of two to four options with a full-width segmented button.
class AppSegmentedField<T> extends StatelessWidget {
  const AppSegmentedField({
    super.key,
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.hint,
  });
  final String label;
  final String? hint;
  final List<AppChoice<T>> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final selected = choices.where((c) => c.value == value).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, hint: hint),
        SizedBox(
          width: double.infinity,
          child: SegmentedChoice<T>(
            choices: {for (final c in choices) c.value: context.l10n.dataLoose(c.label)},
            value: value,
            onChanged: onChanged,
          ),
        ),
        if (selected?.hint != null) ...[SizedBox(height: context.space(8)), _ChoiceHint(selected!.hint!)],
      ],
    );
  }
}

/// A switch on a tonal surface, with an icon, title and explanation.
class AppSwitchCard extends StatelessWidget {
  const AppSwitchCard({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.icon,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return GlassSurface(
      color: value ? ThemeRoles.selectedFill(context) : null,
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 12, 12, 12)),
        child: Row(
          children: [
            if (icon != null) ...[
              Icon(icon, color: value ? ThemeRoles.selectedInk(context) : scheme.onSurfaceVariant),
              SizedBox(width: context.space(14)),
            ],
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
                  ),
                  if (subtitle != null) ...[
                    SizedBox(height: context.space(2)),
                    Text(
                      subtitle!,
                      style: TextStyle(fontSize: context.text.small, height: 1.3, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: context.space(10)),
            PackSwitch(value: value, onChanged: onChanged),
          ],
        ),
      ),
    );
  }
}

/// Something to agree to or to tick in a form: all of its line can be tapped.
class AppCheckRow extends StatelessWidget {
  const AppCheckRow({super.key, required this.label, required this.value, required this.onChanged, this.color});
  final String label;
  final bool value;
  final ValueChanged<bool>? onChanged;

  /// Of the words, where it is not on the usual ground.
  final Color? color;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: InkWell(
      customBorder: context.style.shape(AppShape.controlOf(context)),
      onTap: onChanged == null ? null : () => onChanged!(!value),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            Checkbox(value: value, onChanged: onChanged == null ? null : (v) => onChanged!(v ?? false)),
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: context.text.label, height: 1.4, color: color ?? context.palette.ink),
              ),
            ),
            SizedBox(width: context.space(12)),
          ],
        ),
      ),
    ),
  );
}

/// A destructive confirmation: the action button stays disabled until the
/// operator ticks that they understand.
class AppConfirmCheck extends StatelessWidget {
  const AppConfirmCheck({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) => Material(
    color: context.palette.danger.withValues(alpha: .12),
    shape: context.style.shape(AppShape.innerOf(context)),
    clipBehavior: Clip.antiAlias,
    child: Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
      child: AppCheckRow(label: label, value: value, onChanged: onChanged),
    ),
  );
}

/// A thin rounded progress meter that animates to [value] (0–1).
class AppMeter extends StatelessWidget {
  const AppMeter({super.key, required this.value, this.color, this.height = 8});
  final double value;
  final Color? color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: value.isFinite ? value.clamp(0.0, 1.0) : 0.0),
      duration: context.motion(650),
      curve: context.motionCurve,
      builder: (context, v, _) => Container(
        height: height,
        decoration: ShapeDecoration(color: context.surfaceColor(SurfaceRole.inset), shape: context.style.shape(height)),
        alignment: AlignmentDirectional.centerStart,
        child: FractionallySizedBox(
          widthFactor: v,
          child: DecoratedBox(
            decoration: ShapeDecoration(color: color ?? scheme.primary, shape: context.style.shape(height)),
            child: const SizedBox.expand(),
          ),
        ),
      ),
    );
  }
}
