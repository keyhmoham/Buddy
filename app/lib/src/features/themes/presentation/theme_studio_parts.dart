import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/theme/app_theme.dart';
import '../../../design/customization/theme_pack.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../design/widgets/app_fab.dart';
import '../../../design/tokens/control_recipe.dart';
import '../../../design/theme/pack_switch.dart';

class LanguagePreview extends StatelessWidget {
  const LanguagePreview({required this.pack});

  final ThemePack pack;

  @override
  Widget build(BuildContext context) {
    final theme = AppTheme.fromPack(pack, Theme.of(context).brightness);
    return Theme(
      data: theme,
      child: SoftCard(
        padding: const EdgeInsets.all(AppSpacing.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              '${pack.language.label} · ${context.l10n.dataLoose(pack.meta.name)}',
              style: Theme.of(context).textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: AppSpacing.sm,
              runSpacing: AppSpacing.sm,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                FilledButton(onPressed: () {}, child: Text(context.l10n.primary)),
                OutlinedButton(onPressed: () {}, child: Text(context.l10n.outline)),
                TextButton(onPressed: () {}, child: Text(context.l10n.text)),
                Chip(label: Text(context.l10n.chip)),
                SkyFab(onPressed: () {}, icon: AppIcons.plus, mini: true),
              ],
            ),
            const SizedBox(height: AppSpacing.sm),
            TextField(
              decoration: InputDecoration(
                labelText: context.l10n.inputField,
                hintText: context.l10n.typedInThisLanguage,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            SoftCard(
              child: Text(
                context.l10n.cardPanelChromeFollowsTheLanguage,
                style: Theme.of(context).textTheme.bodySmall,
              ),
            ),
            const SizedBox(height: AppSpacing.sm),
            const _PreviewToggles(),
            const SizedBox(height: AppSpacing.sm),
            Slider(value: .45, onChanged: (_) {}),
          ],
        ),
      ),
    );
  }
}

class _PreviewToggles extends StatefulWidget {
  const _PreviewToggles();

  @override
  State<_PreviewToggles> createState() => _PreviewTogglesState();
}

class _PreviewTogglesState extends State<_PreviewToggles> {
  bool _on = true;
  bool _check = true;

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: AppSpacing.md,
      runSpacing: AppSpacing.sm,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        PackSwitch(
          value: _on,
          onChanged: (v) => setState(() => _on = v),
          showIcons: true,
        ),
        Checkbox(
          value: _check,
          onChanged: (v) => setState(() => _check = v ?? false),
        ),
        RadioGroup<bool>(
          groupValue: _check,
          onChanged: (v) => setState(() => _check = v ?? false),
          child: const Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Radio<bool>(value: true),
              Radio<bool>(value: false),
            ],
          ),
        ),
      ],
    );
  }
}

class PartAccentRow extends StatelessWidget {
  const PartAccentRow({
    required this.part,
    required this.color,
    required this.fallback,
    required this.onChanged,
  });

  final ThemePartId part;
  final Color? color;
  final Color fallback;
  final ValueChanged<Color?> onChanged;

  static const _presets = [
    Color(0xFF8B7BFF),
    Color(0xFF58D7FF),
    Color(0xFF43D39E),
    Color(0xFFFFB648),
    Color(0xFFFF6B79),
    Color(0xFF2A78D6),
    Color(0xFF0D9488),
    Color(0xFF64748B),
  ];

  Future<void> _editHex(BuildContext context) async {
    final controller = TextEditingController(
      text: colorToHex(color ?? fallback),
    );
    final result = await showDialog<Color?>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('${part.label} accent'),
        content: TextField(
          controller: controller,
          decoration: InputDecoration(
            labelText: context.l10n.hexColour,
            hintText: '#RRGGBB',
          ),
          autofocus: true,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, null),
            child: Text(context.l10n.clear),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () {
              final parsed = parseColor(controller.text.trim());
              Navigator.pop(context, parsed ?? color ?? fallback);
            },
            child: Text(context.l10n.apply),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null && color != null) {
      onChanged(null);
    } else if (result != null) {
      onChanged(result);
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final current = color ?? fallback;
    return Padding(
      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
      child: SoftCard(
        padding: const EdgeInsetsDirectional.fromSTEB(
          AppSpacing.md,
          AppSpacing.sm,
          AppSpacing.sm,
          AppSpacing.sm,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 22,
                  height: 22,
                  decoration: BoxDecoration(
                    color: current,
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(color: scheme.outlineVariant),
                  ),
                ),
                const SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    part.label,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
                if (color != null)
                  TextButton(
                    onPressed: () => onChanged(null),
                    child: Text(context.l10n.reset),
                  ),
                TextButton(
                  onPressed: () => _editHex(context),
                  child: Text(context.l10n.hex),
                ),
              ],
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final preset in _presets)
                  InkWell(
                    onTap: () => onChanged(preset),
                    borderRadius: BorderRadius.circular(12),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        color: preset,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: current.toARGB32() == preset.toARGB32()
                              ? scheme.onSurface
                              : scheme.outlineVariant,
                          width: current.toARGB32() == preset.toARGB32()
                              ? 2
                              : 1,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
            if (color == null)
              Padding(
                padding: const EdgeInsets.only(top: 4),
                child: Text(
                  context.l10n.usingPaletteAccent,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class RecipeEditor extends StatelessWidget {
  const RecipeEditor({required this.recipe, required this.onChanged});

  final ControlRecipe recipe;
  final ValueChanged<ControlRecipe> onChanged;

  @override
  Widget build(BuildContext context) {
    return SoftCard(
      padding: const EdgeInsets.all(AppSpacing.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final shape in ShapeKind.values)
                ChoiceChip(
                  label: Text(shape.name),
                  selected: recipe.shape == shape,
                  onSelected: (_) => onChanged(recipe.copyWith(shape: shape)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Wrap(
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.sm,
            children: [
              for (final fill in FillKind.values)
                ChoiceChip(
                  label: Text(fill.name),
                  selected: recipe.fill == fill,
                  onSelected: (_) => onChanged(recipe.copyWith(fill: fill)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(context.l10n.radius(recipe.radius.toStringAsFixed(0))),
          Slider(
            value: recipe.radius.clamp(0, 48),
            max: 48,
            onChanged: (v) => onChanged(recipe.copyWith(radius: v)),
          ),
          Text(context.l10n.border(recipe.borderWidth.toStringAsFixed(0))),
          Slider(
            value: recipe.borderWidth.clamp(0, 4),
            max: 4,
            divisions: 8,
            onChanged: (v) => onChanged(recipe.copyWith(borderWidth: v)),
          ),
          Text(context.l10n.elevation(recipe.elevation.toStringAsFixed(0))),
          Slider(
            value: recipe.elevation.clamp(0, 12),
            max: 12,
            divisions: 12,
            onChanged: (v) => onChanged(recipe.copyWith(elevation: v)),
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.l10n.ink,
            style: Theme.of(context).textTheme.labelMedium,
          ),
          Wrap(
            spacing: AppSpacing.sm,
            children: [
              for (final ink in InkKind.values)
                ChoiceChip(
                  label: Text(ink.name),
                  selected: recipe.ink == ink,
                  onSelected: (_) => onChanged(recipe.copyWith(ink: ink)),
                ),
            ],
          ),
          const SizedBox(height: AppSpacing.sm),
          Text(
            context.l10n.motionPressMs(recipe.motion.pressScale.toStringAsFixed(2), recipe.motion.durationMs),
          ),
          Slider(
            value: recipe.motion.pressScale.clamp(0.85, 1.0),
            min: 0.85,
            max: 1,
            onChanged: (v) => onChanged(
              recipe.copyWith(
                motion: recipe.motion.copyWith(pressScale: v),
              ),
            ),
          ),
          Text(context.l10n.glow(recipe.effects.glow.toStringAsFixed(0))),
          Slider(
            value: recipe.effects.glow.clamp(0, 32),
            max: 32,
            onChanged: (v) => onChanged(
              recipe.copyWith(
                effects: recipe.effects.copyWith(glow: v),
              ),
            ),
          ),
          Text(context.l10n.sheen(recipe.effects.sheen.toStringAsFixed(2))),
          Slider(
            value: recipe.effects.sheen.clamp(0, 1),
            max: 1,
            onChanged: (v) => onChanged(
              recipe.copyWith(
                effects: recipe.effects.copyWith(sheen: v),
              ),
            ),
          ),
          Text(context.l10n.opacity(recipe.effects.opacity.toStringAsFixed(2))),
          Slider(
            value: recipe.effects.opacity.clamp(0.2, 1),
            min: 0.2,
            max: 1,
            onChanged: (v) => onChanged(
              recipe.copyWith(
                effects: recipe.effects.copyWith(opacity: v),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
