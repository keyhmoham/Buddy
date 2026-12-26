import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_surface.dart';
import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/theme_roles.dart';
import 'space_computer.dart';

class Preparing extends StatelessWidget {
  const Preparing({required this.step, required this.detail});
  final String step;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56,
                height: 56,
                decoration: BoxDecoration(
                  color: ThemeRoles.wellFill(context),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Icon(
                  AppIcons.rocket,
                  color: ThemeRoles.wellInk(context),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                step,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                detail,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppText.label,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 18),
              ClipRRect(
                borderRadius: BorderRadius.circular(4),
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
  const Problem({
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
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 36, color: scheme.onSurfaceVariant),
              const SizedBox(height: 12),
              Text(
                title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  fontSize: AppText.body,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                text,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppText.label,
                  color: scheme.onSurfaceVariant,
                ),
              ),
              if (log.isNotEmpty) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  constraints: const BoxConstraints(maxHeight: 160),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: context.surfaceColor(SurfaceRole.inset),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: SingleChildScrollView(
                    child: SelectableText(
                      log,
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: AppText.small,
                      ),
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 16),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 8,
                runSpacing: 8,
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
  const DarkPage({required this.state});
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
          padding: const EdgeInsets.all(10),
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
                const Icon(
                  AppIcons.power,
                  size: 20,
                  color: Color(0x40FFFFFF),
                ),
              const SizedBox(height: 6),
              Text(
                state.changing
                    ? state.label
                    : state == ComputerState.awake
                    ? context.l10n.opensInTheApp
                    : context.l10n.asleepWakesWhenOpened,
                style: const TextStyle(color: Color(0x99E8ECEF), fontSize: AppText.small),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}
