import 'package:flutter/material.dart';

import '../../../design/tokens/app_icons.dart';

bool runActive(dynamic status) => status == 'running' || status == 'cancelling';

/// How a run or one of its steps went, as a picture. Its colour is the one of
/// its word everywhere else, see `statusTone`.
IconData runIcon(String status) => switch (status) {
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
