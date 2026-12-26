import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_text.dart';
import '../../../../design/tokens/design_palette.dart';
import 'package:flutter/material.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';

/// The conversation could not be read: why, and a way to ask again.
class MessagesFailed extends StatelessWidget {
  const MessagesFailed({required this.reason, this.onRetry});

  final String reason;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.cloudOff, size: 36, color: scheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(
              context.l10n.messagesCouldNotLoad,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
            ),
            if (reason.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                reason,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              FilledButton.tonal(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
            ],
          ],
        ),
      ),
    );
  }
}

class NoMessages extends StatelessWidget {
  const NoMessages();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: ThemeRoles.wellFill(context),
                borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
              ),
              child: Icon(
                AppIcons.messagesSquare,
                size: 30,
                color: ThemeRoles.wellInk(context),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.noMessagesYet,
              style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.sayHelloOrMentionAnAgent,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact "edited · time" affordance; opens the message's earlier wording.
class EditedLabel extends StatelessWidget {
  const EditedLabel({required this.time, required this.color, this.onTap});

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
              fontSize: AppText.small,
              fontWeight: FontWeight.w700,
              color: color,
              decoration: onTap == null ? null : TextDecoration.underline,
              decorationColor: color.withValues(alpha: .5),
            ),
          ),
          TextSpan(
            text: ' · \u202A$time\u202C',
            style: TextStyle(fontSize: AppText.small, color: color),
          ),
        ],
      ),
    );
    if (onTap == null) return label;
    return Tooltip(
      message: context.l10n.viewEditHistory,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: label,
        ),
      ),
    );
  }
}

/// Marks an agent beside its name.
class AiTag extends StatelessWidget {
  const AiTag();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'AI',
        style: TextStyle(
          fontSize: AppText.small,
          height: 1.55,
          fontWeight: FontWeight.w600,
          color: p.onSoft,
        ),
      ),
    );
  }
}
