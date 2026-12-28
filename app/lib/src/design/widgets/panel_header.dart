import 'package:flutter/material.dart';

import 'sky_ui.dart';

/// The top of a panel or bottom sheet: its name, a line about it, and at the
/// end at most two round actions and the way out, on one line at every width.
class PanelHeader extends StatelessWidget {
  const PanelHeader({super.key, required this.title, this.subtitle = '', this.actions = const [], this.onClose});

  final String title, subtitle;

  /// [RoundAction]s. A panel's main button goes to its end, not up here.
  final List<Widget> actions;
  final VoidCallback? onClose;

  @override
  Widget build(BuildContext context) =>
      SkySectionHeader(title: title, subtitle: subtitle, actions: actions, onClose: onClose);
}
