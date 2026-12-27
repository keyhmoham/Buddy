import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';

/// The conversation could not be read: why, and a way to ask again.
class MessagesFailed extends StatelessWidget {
  const MessagesFailed({super.key, required this.reason, this.onRetry});

  final String reason;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(28)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.cloudOff, size: context.iconSize(36), color: scheme.onSurfaceVariant),
            SizedBox(height: context.space(14)),
            Text(
              context.l10n.messagesCouldNotLoad,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
            ),
            if (reason.isNotEmpty) ...[
              SizedBox(height: context.space(4)),
              Text(
                reason,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              SizedBox(height: context.space(14)),
              FilledButton.tonal(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
            ],
          ],
        ),
      ),
    );
  }
}

class NoMessages extends StatelessWidget {
  const NoMessages({super.key});

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(28)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: ShapeDecoration(
                color: ThemeRoles.wellFill(context),
                shape: context.style.shape(AppShape.innerOf(context)),
              ),
              child: Icon(
                AppIcons.messagesSquare,
                size: context.iconSize(30),
                color: ThemeRoles.wellInk(context),
              ),
            ),
            SizedBox(height: context.space(14)),
            Text(
              context.l10n.noMessagesYet,
              style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
            ),
            SizedBox(height: context.space(4)),
            Text(
              context.l10n.sayHelloOrMentionAnAgent,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact "edited · time" affordance; opens the message's earlier wording.
class EditedLabel extends StatelessWidget {
  const EditedLabel({super.key, required this.time, required this.color, this.onTap});

  final String time;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: context.l10n.edited,
            style: TextStyle(
              fontSize: context.text.small,
              fontWeight: context.weight(700),
              color: color,
              decoration: onTap == null ? null : TextDecoration.underline,
              decorationColor: color.withValues(alpha: .5),
            ),
          ),
          TextSpan(
            text: ' · \u202A$time\u202C',
            style: TextStyle(fontSize: context.text.small, color: color),
          ),
        ],
      ),
    );
    if (onTap == null) return label;
    return Tooltip(
      message: context.l10n.viewEditHistory,
      child: InkWell(
        onTap: onTap,
        customBorder: context.style.shapeOf(context.corners(6)),
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 2, vertical: 1)),
          child: label,
        ),
      ),
    );
  }
}

/// Marks an agent beside its name.
class AiTag extends StatelessWidget {
  const AiTag({super.key});

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 5)),
      decoration: ShapeDecoration(
        color: p.soft,
        shape: context.style.shapeOf(context.corners(6)),
      ),
      child: Text(
        'AI',
        style: TextStyle(
          fontSize: context.text.small,
          height: 1.55,
          fontWeight: context.weight(600),
          color: p.onSoft,
        ),
      ),
    );
  }
}
