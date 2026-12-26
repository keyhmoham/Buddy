import 'package:flutter/material.dart';
import '../../../design/tokens/app_icons.dart';

bool active(dynamic status) => status == 'running' || status == 'cancelling';

IconData statusIcon(String status) => switch (status) {
  'succeeded' => AppIcons.circleCheck,
  'planned' => AppIcons.clipboardCheck,
  'reused' => AppIcons.rotateCcw,
  'failed' || 'interrupted' => AppIcons.circleAlert,
  'rolled_back' => AppIcons.undo2,
  'cancelled' => AppIcons.circleX,
  'skipped' => AppIcons.skipForward,
  'running' || 'cancelling' => AppIcons.timer,
  _ => AppIcons.circle,
};

Color statusColor(BuildContext context, String status) {
  final scheme = Theme.of(context).colorScheme;
  return switch (status) {
    'succeeded' || 'planned' || 'reused' => Colors.green.shade600,
    'failed' || 'interrupted' || 'rolled_back' => scheme.error,
    'running' || 'cancelling' => scheme.primary,
    _ => scheme.onSurfaceVariant,
  };
}
