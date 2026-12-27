import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_colors.dart';
import '../../design/tokens/app_spacing.dart';
import '../../design/tokens/theme_surface.dart';
import 'pet.dart';
import 'pet_labels.dart';
import 'pet_look.dart';

void _selectionHaptic() {
  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
    HapticFeedback.selectionClick();
  }
}

/// Where someone makes their creature: it stands in a soft stage in its own
/// colour and can be poked, a few colours to pick from, a topper, extras, a
/// pattern and a pair of eyes, and a button for a surprise. Ported from the
/// Expo client's `PetCreator.tsx`; the result is a [PetLook] the caller keeps
/// as the avatar string.
class PetCreator extends StatefulWidget {
  const PetCreator({
    super.key,
    required this.value,
    required this.onChanged,
    this.seasonal = false,
  });

  final PetLook value;
  final ValueChanged<PetLook> onChanged;

  /// Admin only: the seasonal hats as well.
  final bool seasonal;

  @override
  State<PetCreator> createState() => _PetCreatorState();
}

class _PetCreatorState extends State<PetCreator> {
  PetMood _mood = PetMood.idle;

  @override
  Widget build(BuildContext context) {
    final l = context.l10n;
    final scheme = Theme.of(context).colorScheme;
    final value = widget.value;
    final hex = petColorOf(value.color);
    const gap = AppSpacing.xs;

    final moods = [
      (PetMood.idle, l.petMoodChill),
      (PetMood.working, l.petMoodBusy),
      (PetMood.asking, l.petMoodCurious),
      (PetMood.sleeping, l.petMoodSleepy),
    ];

    Widget label(String text) => Padding(
      padding: context.insets(const EdgeInsets.only(top: AppSpacing.xxs)),
      child: Text(
        text,
        style: TextStyle(
          fontSize: context.text.label,
          fontWeight: context.weight(500),
          color: scheme.onSurfaceVariant,
        ),
      ),
    );

    Widget option({
      required String group,
      required PetOption item,
      required bool on,
      required PetLook preview,
      required VoidCallback onTap,
      bool adminOnly = false,
    }) {
      final name = petOptionLabel(l, group, item.id);
      return Semantics(
        button: true,
        selected: on,
        label: adminOnly ? l.petAdminOnly(name) : name,
        child: GestureDetector(
          onTap: () {
            _selectionHaptic();
            onTap();
          },
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 72),
                padding: context.insets(const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 10,
                )),
                decoration: ShapeDecoration(
                  color: on ? hex.withValues(alpha: .08) : null,
                  shape: context.style.shapeOf(context.corners(14), side: BorderSide(
                    color: on ? hex : scheme.outlineVariant,
                    style: BorderStyle.solid,
                  )),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Pet(size: 40, look: preview, animated: false),
                    SizedBox(height: context.space(2)),
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(500),
                        color: on ? hex : scheme.onSurface,
                      ),
                    ),
                  ],
                ),
              ),
              if (adminOnly)
                PositionedDirectional(
                  top: -8,
                  end: -6,
                  child: Container(
                    padding: context.insets(const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 2,
                    )),
                    decoration: ShapeDecoration(
                      color: AppColors.warningOf(context),
                      shape: context.style.shapeOf(context.corners(999)),
                    ),
                    child: Text(
                      l.petAdmin,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(700),
                        letterSpacing: .3,
                        color: scheme.onPrimary,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      );
    }

    Widget row(List<Widget> children) =>
        Wrap(spacing: gap, runSpacing: gap, children: children);

    final accessories = [
      ...petAccessories,
      if (widget.seasonal) ...petSeasonal,
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: context.insets(const EdgeInsets.only(
            top: AppSpacing.lg,
            bottom: AppSpacing.sm,
          )),
          decoration: ShapeDecoration(
            color: hex.withValues(alpha: .12),
            shape: context.style.shapeOf(context.corners(20), side: BorderSide(color: hex.withValues(alpha: .25))),
          ),
          child: Column(
            children: [
              Pet(
                size: 116,
                look: value,
                mood: _mood,
                interactive: true,
                semanticLabel: l.petYourCreature,
              ),
              const SizedBox(height: gap),
              Text(
                l.petGiveTap,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
              const SizedBox(height: gap),
              GestureDetector(
                onTap: () {
                  if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
                    HapticFeedback.lightImpact();
                  }
                  widget.onChanged(randomPetLook(value));
                },
                child: Semantics(
                  button: true,
                  label: l.petSurprise,
                  child: Container(
                    padding: context.insets(const EdgeInsets.symmetric(
                      vertical: 8,
                      horizontal: AppSpacing.md,
                    )),
                    decoration: ShapeDecoration(
                      color: context.surfaceColor(SurfaceRole.card),
                      shape: context.style.shapeOf(context.corners(999), side: BorderSide(color: hex.withValues(alpha: .33))),
                    ),
                    child: Text(
                      l.petSurprise,
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontWeight: context.weight(700),
                        color: hex,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: gap),
        Wrap(
          alignment: WrapAlignment.center,
          spacing: context.space(6),
          runSpacing: context.space(6),
          children: [
            for (final (id, text) in moods)
              Semantics(
                button: true,
                selected: _mood == id,
                child: GestureDetector(
                  onTap: () {
                    _selectionHaptic();
                    setState(() => _mood = id);
                  },
                  child: Container(
                    padding: context.insets(const EdgeInsets.symmetric(
                      vertical: 5,
                      horizontal: 12,
                    )),
                    decoration: ShapeDecoration(
                      color: _mood == id ? hex.withValues(alpha: .13) : null,
                      shape: context.style.shapeOf(context.corners(999), side: BorderSide(
                        color: _mood == id ? hex : scheme.outlineVariant,
                      )),
                    ),
                    child: Text(
                      text,
                      style: TextStyle(
                        fontSize: context.text.small,
                        fontWeight: context.weight(500),
                        color: _mood == id ? hex : scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        label(l.petColour),
        Wrap(
          spacing: context.space(10),
          runSpacing: context.space(10),
          children: [
            for (final c in petColors)
              Semantics(
                button: true,
                selected: value.color == c.id,
                label: petOptionLabel(l, 'color', c.id),
                child: GestureDetector(
                  onTap: () {
                    _selectionHaptic();
                    widget.onChanged(value.copyWith(color: c.id));
                  },
                  child: Container(
                    width: 38,
                    height: 38,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: value.color == c.id
                            ? c.color
                            : Colors.transparent,
                        width: 2,
                      ),
                    ),
                    child: Container(
                      width: 28,
                      height: 28,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: c.color,
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
        label(l.petTopper),
        row([
          for (final t in petToppers)
            option(
              group: 'topper',
              item: t,
              on: value.topper == t.id,
              preview: value.copyWith(topper: t.id),
              onTap: () => widget.onChanged(value.copyWith(topper: t.id)),
            ),
        ]),
        label(l.petExtras),
        row([
          for (final a in accessories)
            option(
              group: 'accessory',
              item: a,
              on: value.accessory == a.id,
              preview: value.copyWith(accessory: a.id),
              adminOnly: petSeasonal.any((x) => x.id == a.id),
              onTap: () => widget.onChanged(value.copyWith(accessory: a.id)),
            ),
        ]),
        label(l.petPattern),
        row([
          for (final p in petPatterns)
            option(
              group: 'pattern',
              item: p,
              on: value.pattern == p.id,
              preview: value.copyWith(pattern: p.id),
              onTap: () => widget.onChanged(value.copyWith(pattern: p.id)),
            ),
        ]),
        label(l.petEyes),
        row([
          for (final e in petEyes)
            option(
              group: 'eyes',
              item: e,
              on: value.eyes == e.id,
              preview: value.copyWith(eyes: e.id),
              onTap: () => widget.onChanged(value.copyWith(eyes: e.id)),
            ),
        ]),
      ],
    );
  }
}
