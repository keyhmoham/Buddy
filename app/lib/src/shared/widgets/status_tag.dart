import 'package:flutter/material.dart';

import 'sky_ui.dart';

/// A state in its colour.
class StatusTag extends StatelessWidget {
  const StatusTag(this.text, this.color, {super.key});
  final String text;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      SoftMetaChip(label: text, accent: color);
}
