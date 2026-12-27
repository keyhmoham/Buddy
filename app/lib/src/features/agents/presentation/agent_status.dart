import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_colors.dart';

Color statusColor(BuildContext context, String status) => switch (status) {
      'running' => AppColors.successOf(context),
      'paused' => AppColors.warningOf(context),
      'failed' => AppColors.dangerOf(context),
      _ => Theme.of(context).colorScheme.onSurfaceVariant,
    };

String statusLabel(String status) => switch (status) {
      'running' => appL10n.running,
      'paused' => appL10n.paused,
      'stopped' => appL10n.stopped,
      'pending' => appL10n.pending,
      'failed' => appL10n.failed,
      _ => status,
    };

/// Soft glowing indicator for live / running state.
///
/// Uses a finite breathe animation (not [AnimationController.repeat]) so
/// widget tests that call [WidgetTester.pumpAndSettle] can complete.
class LiveDot extends StatefulWidget {
  const LiveDot({super.key, required this.color, this.size = 7});

  final Color color;
  final double size;

  @override
  State<LiveDot> createState() => _LiveDotState();
}

class _LiveDotState extends State<LiveDot> with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 900),
  );

  @override
  void initState() {
    super.initState();
    // Two soft breathes, then rest at a lit glow.
    _pulse.forward().then((_) {
      if (!mounted) return;
      _pulse.reverse().then((_) {
        if (!mounted) return;
        _pulse.forward().then((_) {
          if (mounted) _pulse.value = 1;
        });
      });
    });
  }

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _pulse,
        builder: (context, _) {
          final t = Curves.easeInOut.transform(_pulse.value);
          return Container(
            width: widget.size,
            height: widget.size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: widget.color,
              boxShadow: [
                BoxShadow(
                  color: widget.color.withValues(alpha: .3 + .4 * t),
                  blurRadius: 3 + 5 * t,
                  spreadRadius: .4 + .8 * t,
                ),
              ],
            ),
          );
        },
      );
}
