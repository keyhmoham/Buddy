import 'package:flutter/material.dart';

import 'sky_ui.dart';

/// A small label in its colour.
class MiniTag extends StatelessWidget {
  const MiniTag(this.label, this.color, {super.key});
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) =>
      SoftMetaChip(label: label, accent: color);
}
