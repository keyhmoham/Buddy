import 'package:flutter/material.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_surface.dart';

/// A placeholder comment shown while the comments load.
class CommentSkeleton extends StatelessWidget {
  const CommentSkeleton({required this.wide});
  final bool wide;

  @override
  Widget build(BuildContext context) {
    final tone = context.surfaceColor(SurfaceRole.inset);
    Widget bar(double width, double height) => Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: tone,
        borderRadius: BorderRadius.circular(12),
      ),
    );
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 10, 16, 6),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          CircleAvatar(radius: 17, backgroundColor: tone),
          const SizedBox(width: 10),
          Expanded(
            child: LayoutBuilder(
              builder: (context, box) => Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  bar(box.maxWidth * .35, 12),
                  const SizedBox(height: 8),
                  bar(box.maxWidth * (wide ? .9 : .65), 12),
                  const SizedBox(height: 6),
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
  const EmptyState({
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
      padding: const EdgeInsets.fromLTRB(32, 36, 32, 24),
      child: Column(
        children: [
          Container(
            width: 64,
            height: 64,
            decoration: BoxDecoration(
              color: context.surfaceColor(SurfaceRole.inset),
              shape: BoxShape.circle,
            ),
            child: Icon(icon, size: 30, color: scheme.onSurfaceVariant),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
          ),
          if (action != null) ...[const SizedBox(height: 12), action!],
        ],
      ),
    );
  }
}
