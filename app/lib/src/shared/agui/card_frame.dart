import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';

/// How a card's state reads: the tone picks the colour of its pill.
enum AgUiTone { info, success, warning, danger, neutral }

/// The words agents use for a tone (`tone`, `kind`, `severity`, `status`).
AgUiTone agUiToneOf(Object? value, {AgUiTone fallback = AgUiTone.info}) {
  switch ('${value ?? ''}'.trim().toLowerCase()) {
    case 'success':
    case 'good':
    case 'ok':
    case 'done':
    case 'tip':
    case 'positive':
      return AgUiTone.success;
    case 'warning':
    case 'warn':
    case 'caution':
    case 'pending':
      return AgUiTone.warning;
    case 'error':
    case 'danger':
    case 'critical':
    case 'important':
    case 'bad':
    case 'failed':
    case 'negative':
      return AgUiTone.danger;
    case 'neutral':
    case 'muted':
    case 'default':
      return AgUiTone.neutral;
    case 'info':
    case 'note':
      return AgUiTone.info;
  }
  return fallback;
}

Color agUiToneColor(BuildContext context, AgUiTone tone) {
  final scheme = Theme.of(context).colorScheme;
  return switch (tone) {
    AgUiTone.info => scheme.primary,
    AgUiTone.success => scheme.primary,
    AgUiTone.warning => scheme.tertiary,
    AgUiTone.danger => scheme.error,
    AgUiTone.neutral => scheme.onSurfaceVariant,
  };
}

/// The one frame every card an agent puts in a chat shares: a tinted glyph,
/// the words, the card's state as a pill at the right, then its body. A card
/// that is answered keeps its answer in it.
class AgUiCard extends StatelessWidget {
  const AgUiCard({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle = '',
    this.tone = AgUiTone.info,
    this.status = '',
    this.statusTone = AgUiTone.neutral,
    this.children = const [],
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final AgUiTone tone;

  /// A short state ("Needs you", "Allowed"); empty for none.
  final String status;
  final AgUiTone statusTone;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = agUiToneColor(context, tone);
    final statusColor = agUiToneColor(context, statusTone);
    return Container(
      padding: context.insets(const EdgeInsets.fromLTRB(14, 14, 14, 14)),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: context.corners(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 32,
                height: 32,
                decoration: ShapeDecoration(
                  color: color.withValues(alpha: .14),
                  shape: context.style.shapeOf(context.corners(10)),
                ),
                child: Icon(icon, size: context.iconSize(18), color: color),
              ),
              SizedBox(width: context.space(10)),
              Expanded(
                child: Padding(
                  padding: context.insets(const EdgeInsets.only(top: 1)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontWeight: context.weight(700),
                          fontSize: context.text.body,
                          height: 1.3,
                          color: scheme.onSurface,
                        ),
                      ),
                      if (subtitle.isNotEmpty)
                        Padding(
                          padding: context.insets(const EdgeInsets.only(top: 2)),
                          child: Text(
                            subtitle,
                            style: TextStyle(
                              fontSize: context.text.small,
                              height: 1.3,
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
              if (status.isNotEmpty) ...[
                SizedBox(width: context.space(8)),
                Container(
                  padding: context.insets(const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 3,
                  )),
                  decoration: ShapeDecoration(
                    color: statusColor.withValues(alpha: .14),
                    shape: context.style.shapeOf(context.corners(999)),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: statusColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
          if (children.isNotEmpty) SizedBox(height: context.space(10)),
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) SizedBox(height: context.space(8)),
            children[i],
          ],
        ],
      ),
    );
  }
}

/// A line of help or an error under a card's body.
class AgUiNote extends StatelessWidget {
  const AgUiNote(this.text, {super.key, this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Text(
      text,
      style: TextStyle(
        fontSize: context.text.small,
        height: 1.35,
        color: error ? scheme.error : scheme.onSurfaceVariant,
      ),
    );
  }
}

/// What a person answered, kept on the card.
class AgUiAnswered extends StatelessWidget {
  const AgUiAnswered({super.key, this.text = '', this.prefix = 'You answered'});
  final String text;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Semantics(
      liveRegion: true,
      child: Row(
        children: [
          Icon(AppIcons.circleCheck, size: context.iconSize(16), color: scheme.primary),
          SizedBox(width: context.space(6)),
          Expanded(
            child: Text.rich(
              TextSpan(
                style: TextStyle(
                  fontSize: context.text.label,
                  color: scheme.onSurfaceVariant,
                ),
                children: [
                  TextSpan(text: text.isEmpty ? prefix : '$prefix: '),
                  if (text.isNotEmpty)
                    TextSpan(
                      text: text,
                      style: TextStyle(
                        fontWeight: context.weight(700),
                        color: scheme.onSurface,
                      ),
                    ),
                ],
              ),
              maxLines: 3,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

/// What stands where a card is still being written: soft bars, never half a
/// JSON tree.
class AgUiSkeleton extends StatefulWidget {
  const AgUiSkeleton({super.key});

  @override
  State<AgUiSkeleton> createState() => _AgUiSkeletonState();
}

class _AgUiSkeletonState extends State<AgUiSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pulse = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1400),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _pulse.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    Widget bar(double fraction) => FractionallySizedBox(
      widthFactor: fraction,
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        height: 10,
        decoration: ShapeDecoration(
          color: scheme.outlineVariant,
          shape: context.style.shapeOf(context.corners(5)),
        ),
      ),
    );
    return Semantics(
      label: context.l10n.buildingACard,
      liveRegion: true,
      child: FadeTransition(
        opacity: Tween<double>(begin: .45, end: 1).animate(_pulse),
        child: Container(
          width: 260,
          padding: context.insets(const EdgeInsets.all(14)),
          decoration: context.surfaceDecoration(
            SurfaceRole.inset,
            borderRadius: context.corners(16),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              bar(.42),
              SizedBox(height: context.space(8)),
              bar(.88),
              SizedBox(height: context.space(8)),
              bar(.64),
            ],
          ),
        ),
      ),
    );
  }
}
