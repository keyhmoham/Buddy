import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_text.dart';
import '../../../../design/tokens/design_palette.dart';
import '../../../../design/widgets/chat_parts.dart';
import '../../../../design/widgets/glass_surface.dart';
import '../../../../core/l10n/inline_text.dart';
import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../../shared/agui/agui.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../design/widgets/row_parts.dart';

class WorkingIndicator extends StatefulWidget {
  const WorkingIndicator({
    required this.agent,
    this.detail = '',
    this.draft = '',
    this.waiting = 0,
    this.task = '',
    this.onOpen,
  });
  final String agent;
  final String detail;

  /// What it was asked to do.
  final String task;

  /// Opens the room's work.
  final VoidCallback? onOpen;

  /// The answer being written, shown as it comes.
  final String draft;

  /// Requests waiting after this one.
  final int waiting;

  @override
  State<WorkingIndicator> createState() => _WorkingIndicatorState();
}

class _WorkingIndicatorState extends State<WorkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// What the room works on, as a card like any other; the answer being
  /// written lies above it, as it comes.
  Widget _card(BuildContext context) {
    final p = context.palette;
    final what = widget.task.trim().split('\n').first.trim();
    final detail = widget.detail.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.draft.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
            child: _draft(context, widget.draft.trim()),
          ),
        const SizedBox(height: ChatMetrics.messageGap),
        GlassSurface(
          borderRadius: BorderRadius.circular(AppShape.inner),
          onTap: widget.onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(AppIcons.clock, size: 20, color: p.onSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inlineText(
                          context,
                          'Working: ${what.isEmpty ? widget.agent : what}',
                          'در حال کار: ${what.isEmpty ? widget.agent : what}',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.titleStyle(context),
                      ),
                      Text(
                        [
                          if (what.isNotEmpty) widget.agent,
                          widget.draft.trim().isNotEmpty
                              ? context.l10n.data('writing')
                              : detail.isEmpty
                              ? context.l10n.data('working')
                              : detail,
                          if (widget.waiting > 0)
                            context.l10n.waiting2(widget.waiting),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.subtitleStyle(context),
                      ),
                    ],
                  ),
                ),
                if (widget.onOpen != null) const RowArrow(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A card still being written is never shown as its JSON.
  Widget _draft(BuildContext context, String draft) {
    final shown = parseAgUiBody(parseReplies(draft).text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shown.caption.trim().isNotEmpty)
          Text(
            shown.caption,
            key: const ValueKey('live-draft'),
            style: TextStyle(
              fontSize: AppText.body,
              height: context.flatDesign ? 1.75 : 1.35,
            ),
          ),
        if (shown.pending || shown.surface != null) ...[
          const SizedBox(height: 6),
          const AgUiSkeleton(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (context.flatDesign) return _card(context);
    final scheme = Theme.of(context).colorScheme;
    final draft = widget.draft.trim();
    final detail = draft.isNotEmpty
        ? context.l10n.data('writing')
        : widget.detail.trim().isEmpty
        ? context.l10n.data('working')
        : widget.detail.trim();
    final muted = TextStyle(
      fontSize: AppText.small,
      fontStyle: FontStyle.italic,
      color: scheme.onSurfaceVariant,
    );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsetsDirectional.only(top: 10, start: 38),
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.agent,
                  style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                const SizedBox(width: 8),
                WorkingDots(controller: _controller, color: scheme.primary),
                if (widget.waiting > 0) ...[
                  const SizedBox(width: 8),
                  Text(context.l10n.waiting2(widget.waiting), style: muted),
                ],
              ],
            ),
            if (draft.isNotEmpty) ...[
              const SizedBox(height: 4),
              _draft(context, draft),
            ],
          ],
        ),
      ),
    );
  }
}

class WorkingDots extends StatelessWidget {
  const WorkingDots({required this.controller, required this.color});
  final AnimationController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => SizedBox(
        width: 22,
        height: 12,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(3, (i) {
            // Staggered phase so the dots pulse left-to-right.
            final t = (controller.value * 3 + (2 - i)) % 1.0;
            final opacity = 0.2 + 0.8 * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
            return Opacity(
              opacity: opacity.clamp(0.2, 1.0),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            );
          }),
        ),
      ),
    );
  }
}

String logTitle(String body) {
  final first = body.trim().split('\n').first.trim();
  final lower = first.toLowerCase();
  if (first.startsWith('📋')) return appL10n.dispatching;
  if (lower.contains('execution plan') || lower.startsWith('1.')) return appL10n.plan;
  if (first.startsWith('###')) {
    final t = first.replaceAll('#', '').trim();
    return t.isEmpty ? appL10n.agentContribution : t;
  }
  if (first.startsWith('exit=') || lower.contains('error'))
    return appL10n.sandboxOutput;
  return first.length > 48 ? first.substring(0, 48) + '…' : first;
}

class LogSection extends StatelessWidget {
  const LogSection({
    required this.title,
    required this.body,
    required this.expanded,
    required this.onToggle,
    this.dependencies,
  });

  final String title;
  final String body;
  final bool expanded;
  final VoidCallback onToggle;
  final AppDependencies? dependencies;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 8),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: ThemeRoles.wellFill(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      AppIcons.terminal,
                      size: 15,
                      color: ThemeRoles.wellInk(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.label,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      AppIcons.chevronDown,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: body.trim().isEmpty
                  ? Text(
                      context.l10n.noOutput,
                      style: TextStyle(
                        fontSize: AppText.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : RichPostContent(
                      body,
                      headers: dependencies?.service.authHeaders() ?? const {},
                      resolveUrl: dependencies?.service.resolveContentUrl,
                    ),
            ),
        ],
      ),
    );
  }
}

class FloatingChatPanel extends StatelessWidget {
  const FloatingChatPanel({required this.child, this.flat = false});
  final Widget child;
  final bool flat;
  @override
  Widget build(BuildContext context) => flat
      ? Material(color: context.surfaceColor(SurfaceRole.page), child: child)
      : Container(
          clipBehavior: Clip.antiAlias,
          decoration: context
              .surfaceDecoration(
                SurfaceRole.overlay,
                borderRadius: BorderRadius.circular(30),
              )
              .copyWith(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .12),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        );
}
