import 'package:flutter/material.dart';

import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/theme_surface.dart';

/// A placeholder comment shown while the comments load.
class CommentSkeleton extends StatelessWidget {
  const CommentSkeleton({super.key, required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final tone = context.surfaceColor(SurfaceRole.inset);
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: ShapeDecoration(
        color: tone,
        shape: context.style.shapeOf(context.corners(12)),
      ),
    );
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 10, 16, 6)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: ShapeDecoration(
              color: tone,
              shape: context.style.shapeOf(context.avatarBorderRadius(34)),
            ),
          ),
          SizedBox(width: context.space(10)),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(box.maxWidth * .35, 12),
                  SizedBox(height: context.space(8)),
                  bar(box.maxWidth * (wide ? .9 : .65), 12),
                  SizedBox(height: context.space(6)),
                  bar(box.maxWidth * (wide ? .55 : .4), 12),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  const EmptyState({super.key, 
    required this.icon,
    required this.title,
    required this.text,
    this.action,
  });
  final IconData icon;
  final String title;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(32, 36, 32, 24)),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: context.iconSize(30), color: scheme.onSurfaceVariant),
          ),
          SizedBox(height: context.space(14)),
          Text(
            title,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
          ),
          SizedBox(height: context.space(4)),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...[SizedBox(height: context.space(12)), action!],
        ],
      ),
    );
  }
}
