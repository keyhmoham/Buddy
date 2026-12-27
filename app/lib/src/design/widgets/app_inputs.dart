import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/pack_switch.dart';
import '../theme/shapes.dart';
import '../theme/style_context.dart';
import '../tokens/app_shape.dart';
import '../tokens/theme_roles.dart';
import '../tokens/theme_surface.dart';
import 'glass_surface.dart';
import 'segmented_tab_bar.dart';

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
      padding: context.insets(const EdgeInsets.only(bottom: 10)),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: context.text.body,
                      fontWeight: context.weight(700),
                      color: scheme.onSurface,
                    ),
                  ),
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

/// Pick one of a few options with chips that wrap onto new lines.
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
    final scheme = Theme.of(context).colorScheme;
    final selected = choices.where((c) => c.value == value).firstOrNull;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AppFieldLabel(label, hint: hint),
        Wrap(
          spacing: context.space(8),
          runSpacing: context.space(8),
          children: [
            for (final choice in choices)
              ChoiceChip(
                selected: choice.value == value,
                avatar: choice.icon == null
                    ? null
                    : Icon(
                        choice.icon,
                        size: context.iconSize(18),
                        color: choice.value == value ? scheme.onSecondaryContainer : scheme.onSurfaceVariant,
                      ),
                showCheckmark: choice.icon == null,
                label: Text(context.l10n.dataLoose(choice.label)),
                onSelected: (_) => onChanged(choice.value),
              ),
          ],
        ),
        if (selected?.hint != null) ...[
          SizedBox(height: context.space(8)),
          Text(
            selected!.hint!,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ],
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
    final scheme = Theme.of(context).colorScheme;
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
        if (selected?.hint != null) ...[
          SizedBox(height: context.space(8)),
          Text(
            selected!.hint!,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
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

/// A destructive confirmation: the action button stays disabled until the
/// operator ticks that they understand.
class AppConfirmCheck extends StatelessWidget {
  const AppConfirmCheck({super.key, required this.value, required this.onChanged, required this.label});
  final bool value;
  final ValueChanged<bool> onChanged;
  final String label;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Material(
      color: scheme.errorContainer.withValues(alpha: .45),
      shape: context.style.shape(AppShape.innerOf(context)),
      clipBehavior: Clip.antiAlias,
      child: CheckboxListTile(
        value: value,
        onChanged: (v) => onChanged(v ?? false),
        controlAffinity: ListTileControlAffinity.leading,
        title: Text(
          label,
          style: TextStyle(
            fontSize: context.text.label,
            fontWeight: context.weight(600),
            color: scheme.onErrorContainer,
          ),
        ),
      ),
    );
  }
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
      builder: (context, v, _) => LayoutBuilder(
        builder: (context, constraints) => Container(
          height: height,
          decoration: ShapeDecoration(
            color: context.surfaceColor(SurfaceRole.inset),
            shape: context.style.shape(height),
          ),
          alignment: AlignmentDirectional.centerStart,
          child: Container(
            width: constraints.maxWidth * v,
            decoration: ShapeDecoration(color: color ?? scheme.primary, shape: context.style.shape(height)),
          ),
        ),
      ),
    );
  }
}

/// A [ListTile] that turns something on and off.
class AppSwitchTile extends StatelessWidget {
  const AppSwitchTile({
    super.key,
    required this.title,
    required this.value,
    required this.onChanged,
    this.subtitle,
    this.secondary,
    this.contentPadding,
  });
  final Widget title;
  final Widget? subtitle, secondary;
  final bool value;
  final ValueChanged<bool>? onChanged;
  final EdgeInsetsGeometry? contentPadding;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: ListTile(
      contentPadding: contentPadding,
      leading: secondary,
      title: title,
      subtitle: subtitle,
      enabled: onChanged != null,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: PackSwitch(value: value, onChanged: onChanged),
    ),
  );
}
