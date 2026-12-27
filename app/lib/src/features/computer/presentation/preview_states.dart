import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../domain/models/computer.dart';

class Preparing extends StatelessWidget {
  const Preparing({super.key, required this.step, required this.detail});
  final String step;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: context.insets(const EdgeInsets.all(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: ShapeDecoration(
                  color: ThemeRoles.wellFill(context),
                  shape: context.style.shapeOf(context.corners(20)),
                ),
                child: Icon(
                  AppIcons.rocket,
                  color: ThemeRoles.wellInk(context),
                ),
              ),
              SizedBox(height: context.space(16)),
              Text(
                step,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.body,
                  fontWeight: context.weight(700),
                ),
              ),
              SizedBox(height: context.space(4)),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.label,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              SizedBox(height: context.space(18)),
              CornerClip(
                corners: context.corners(4),
                child: const LinearProgressIndicator(minHeight: 4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class Problem extends StatelessWidget {
  const Problem({super.key, 
    required this.icon,
    required this.title,
    required this.text,
    required this.primary,
    this.secondary,
    this.log = '',
  });
  final IconData icon;
  final String title;
  final String text;
  final String log;
  final (String, VoidCallback) primary;
  final (String, VoidCallback)? secondary;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: context.insets(const EdgeInsets.all(24)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: context.iconSize(36), color: scheme.onSurfaceVariant),
              SizedBox(height: context.space(12)),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.body,
                  fontWeight: context.weight(700),
                ),
              ),
              SizedBox(height: context.space(4)),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.label,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (log.isNotEmpty) ...[
                SizedBox(height: context.space(12)),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: context.insets(const EdgeInsets.all(10)),
                  decoration: ShapeDecoration(
                    color: context.surfaceColor(SurfaceRole.inset),
                    shape: context.style.shapeOf(context.corners(12)),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      log,
                      style: TextStyle(
                        fontFamily: 'monospace',
                        fontSize: context.text.small,
                      ),
                    ),
                  ),
                ),
              ],
              SizedBox(height: context.space(16)),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: context.space(8),
                runSpacing: context.space(8),
                children: [
                  if (secondary != null)
                    OutlinedButton(
                      onPressed: secondary!.$2,
                      child: Text(secondary!.$1),
                    ),
                  FilledButton(onPressed: primary.$2, child: Text(primary.$1)),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class DarkPage extends StatelessWidget {
  const DarkPage({super.key, required this.state});
  final ComputerState state;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: const BoxDecoration(
      gradient: LinearGradient(
        begin: AlignmentDirectional.topStart,
        end: AlignmentDirectional.bottomEnd,
        colors: [Color(0xFF0D1117), Color(0xFF07090C)],
      ),
    ),
    child: Center(
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Padding(
          padding: context.insets(const EdgeInsets.all(10)),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (state.changing)
                const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(
                  AppIcons.power,
                  size: context.iconSize(20),
                  color: const Color(0x40FFFFFF),
                ),
              SizedBox(height: context.space(6)),
              Text(
                state.changing
                    ? state.label
                    : state == ComputerState.awake
                    ? context.l10n.opensInTheApp
                    : context.l10n.asleepWakesWhenOpened,
                style: TextStyle(color: const Color(0x99E8ECEF), fontSize: context.text.small),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
