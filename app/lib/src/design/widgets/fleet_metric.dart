import 'package:flutter/material.dart';

import '../theme/style_context.dart';
import 'row_parts.dart';
import 'soft_card.dart';

/// Slim metric cell used across account, settings, and panel strips:
/// quiet label, large value, optional live accent. Quiet pack surface.
class FleetMetric extends StatelessWidget {
  const FleetMetric({super.key, required this.label, required this.value, this.hint, this.color, this.live = false});

  final String label;
  final String value;
  final String? hint;
  final Color? color;
  final bool live;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = color ?? scheme.primary;
    return SoftCard(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
          SizedBox(height: context.space(3)),
          Row(
            children: [
              Flexible(
                child: Text(
                  value,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.heading,
                    height: 1.1,
                    fontWeight: context.weight(700),
                    color: live ? accent : scheme.onSurface,
                  ),
                ),
              ),
              if (live) ...[
                SizedBox(width: context.space(8)),
                Container(
                  width: 7,
                  height: 7,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: accent),
                ),
              ],
            ],
          ),
          if (hint != null && hint!.isNotEmpty) ...[
            SizedBox(height: context.space(3)),
            Text(
              hint!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: context.text.small,
                fontWeight: context.weight(600),
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ],
      ),
    );
  }
}
