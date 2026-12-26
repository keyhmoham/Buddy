import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/props/chat_props.dart';
import '../../../../design/customization/props/text_props.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/glass_surface.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../shared/agui/agui.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/customization/app_style.dart';

class WorkingIndicator extends StatelessWidget {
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

  /// What the room works on, as a card like any other; the answer being
  /// written lies above it, as it comes.
  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final what = task.trim().split('\n').first.trim();
    final doing = detail.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (draft.trim().isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(6, 10, 6, 0)),
            child: _draft(context, draft.trim()),
          ),
        SizedBox(height: context.space(context.style(ChatProps.gap))),
        GlassSurface(
          borderRadius: context.corners(AppShape.inner),
          onTap: onOpen,
          child: Padding(
            padding: context.insets(
              const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            ),
            child: Row(
              children: [
                Icon(
                  AppIcons.clock,
                  size: context.iconSize(20),
                  color: p.onSoft,
                ),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inlineText(
                          context,
                          'Working: ${what.isEmpty ? agent : what}',
                          'در حال کار: ${what.isEmpty ? agent : what}',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.titleStyle(context),
                      ),
                      Text(
                        [
                          if (what.isNotEmpty) agent,
                          draft.trim().isNotEmpty
                              ? context.l10n.data('writing')
                              : doing.isEmpty
                              ? context.l10n.data('working')
                              : doing,
                          if (waiting > 0) context.l10n.waiting2(waiting),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.subtitleStyle(context),
                      ),
                    ],
                  ),
                ),
                if (onOpen != null) const RowArrow(),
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
              fontSize: context.text.body,
              height: context.style(TextProps.longLine),
            ),
          ),
        if (shown.pending || shown.surface != null) ...[
          SizedBox(height: context.space(6)),
          const AgUiSkeleton(),
        ],
      ],
    );
  }
}

String logTitle(String body) {
  final first = body.trim().split('\n').first.trim();
  final lower = first.toLowerCase();
  if (first.startsWith('📋')) return appL10n.dispatching;
  if (lower.contains('execution plan') || lower.startsWith('1.'))
    return appL10n.plan;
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
      margin: context.insets(const EdgeInsets.only(top: 10)),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            customBorder: context.style.shape(AppShape.controlOf(context)),
            child: Padding(
              padding: context.insetsDirectional(
                const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 8),
              ),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: ShapeDecoration(
                      color: ThemeRoles.wellFill(context),
                      shape: context.style.shapeOf(context.corners(9)),
                    ),
                    child: Icon(
                      AppIcons.terminal,
                      size: context.iconSize(15),
                      color: ThemeRoles.wellInk(context),
                    ),
                  ),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontWeight: context.weight(700),
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: context.motion(200),
                    child: Icon(
                      AppIcons.chevronDown,
                      size: context.iconSize(20),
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
              padding: context.insets(const EdgeInsets.fromLTRB(10, 4, 10, 10)),
              child: body.trim().isEmpty
                  ? Text(
                      context.l10n.noOutput,
                      style: TextStyle(
                        fontSize: context.text.small,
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
          decoration: context.surfaceDecoration(
            SurfaceRole.overlay,
            borderRadius: context.corners(30),
          ),
          child: Material(type: MaterialType.transparency, child: child),
        );
}
