import 'dart:math' as math;

import 'package:buddy/src/elpian/core/lenient.dart';
import 'package:flutter/material.dart';

import '../../design/customization/props/shape_props.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import 'app_widgets.dart';
import 'charts/viz_canvas.dart';
import 'data_widgets.dart';
import 'palette.dart';
import 'text_views.dart';
import 'values.dart';

/// A chat thread: the person's messages on the right (primary container),
/// others on the left with avatars, consecutive messages grouped, system
/// notes centered, light markdown, a typing indicator and suggestion chips
/// (`select` `{text}`).
class KitChat extends StatelessWidget {
  const KitChat({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final p = VizPalette.of(context);
    final msgs = asRows(props['messages']);
    final me = {'user', 'me', 'self', asText(props['me'])};
    final avatars = asBool(props['showAvatars'], true);
    return LayoutBuilder(
      builder: (context, box) {
        final w = widthIn(box, 360);
        final maxBubble = w * 0.78;
        return SizedBox(
          width: w,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var i = 0; i < msgs.length; i++)
                () {
                  final m = msgs[i];
                  final role = asText(m['role'] ?? m['from'] ?? 'assistant');
                  final mine = me.contains(role);
                  if (role == 'system') {
                    return Padding(
                      padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
                      child: Center(
                        child: Text(
                          asText(m['text']),
                          style: theme.textTheme.labelSmall?.copyWith(color: s.onSurfaceVariant),
                        ),
                      ),
                    );
                  }
                  final prevSame = i > 0 && asText(msgs[i - 1]['role'] ?? msgs[i - 1]['from'] ?? 'assistant') == role;
                  final nextSame =
                      i < msgs.length - 1 && asText(msgs[i + 1]['role'] ?? msgs[i + 1]['from'] ?? 'assistant') == role;
                  final big = Radius.circular(context.style(ShapeProps.bubble)),
                      small = Radius.circular(context.style(ShapeProps.bubbleNear));
                  final bubble = Container(
                    constraints: BoxConstraints(maxWidth: maxBubble),
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 10)),
                    decoration: ShapeDecoration(
                      color: mine ? ThemeRoles.bubbleFill(context) : context.surfaceColor(SurfaceRole.inset),
                      shape: context.style.shapeOf(
                        BorderRadiusDirectional.only(
                          topStart: !mine && prevSame ? small : big,
                          bottomStart: !mine && nextSame ? small : (mine ? big : small),
                          topEnd: mine && prevSame ? small : big,
                          bottomEnd: mine && nextSame ? small : (mine ? small : big),
                        ).resolve(Directionality.of(context)),
                      ),
                    ),
                    child: Text.rich(
                      TextSpan(
                        children: inlineSpans(
                          asText(m['text']),
                          theme.textTheme.bodyMedium!.copyWith(color: s.onSurface, height: 1.4),
                          p,
                        ),
                      ),
                    ),
                  );
                  final meta = (!nextSame && (m['time'] != null || (!mine && m['name'] != null)))
                      ? Padding(
                          padding: EdgeInsetsDirectional.only(
                            top: context.space(3),
                            start: mine ? 0 : (avatars ? context.space(40) : context.space(4)),
                            end: context.space(4),
                          ),
                          child: Text(
                            [
                              if (!mine && m['name'] != null) asText(m['name']),
                              if (m['time'] != null) asText(m['time']),
                            ].join(' · '),
                            style: theme.textTheme.labelSmall?.copyWith(color: s.onSurfaceVariant),
                          ),
                        )
                      : null;
                  return Padding(
                    padding: context.insets(EdgeInsets.only(top: prevSame ? 2 : 10)),
                    child: Column(
                      crossAxisAlignment: mine ? CrossAxisAlignment.end : CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: mine ? MainAxisAlignment.end : MainAxisAlignment.start,
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            if (!mine && avatars) ...[
                              nextSame
                                  ? SizedBox(width: context.space(32))
                                  : KitAvatar(name: asText(m['name'] ?? role), url: looseStr(m['avatar']), size: 32),
                              SizedBox(width: context.space(8)),
                            ],
                            bubble,
                          ],
                        ),
                        ?meta,
                      ],
                    ),
                  );
                }(),
              if (asBool(props['typing']))
                Padding(
                  padding: context.insetsDirectional(EdgeInsetsDirectional.only(top: 10, start: avatars ? 40 : 0)),
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: _Typing(color: s.onSurfaceVariant, bg: context.surfaceColor(SurfaceRole.inset)),
                  ),
                ),
              if (asList(props['suggestions']).isNotEmpty) ...[
                SizedBox(height: context.space(12)),
                Wrap(
                  spacing: context.space(8),
                  runSpacing: context.space(8),
                  alignment: WrapAlignment.end,
                  children: [
                    for (final t in asList(props['suggestions']))
                      ActionChip(
                        label: Text(asText(t)),
                        avatar: Icon(AppIcons.spark, size: context.iconSize(16)),
                        onPressed: () => fire(on, 'select', {'text': asText(t)}),
                      ),
                  ],
                ),
              ],
            ],
          ),
        );
      },
    );
  }
}

class _Typing extends StatefulWidget {
  const _Typing({required this.color, required this.bg});
  final Color color, bg;

  @override
  State<_Typing> createState() => _TypingState();
}

class _TypingState extends State<_Typing> with SingleTickerProviderStateMixin {
  late final AnimationController _a = AnimationController(vsync: this, duration: const Duration(milliseconds: 1200))
    ..repeat();

  @override
  void dispose() {
    _a.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Container(
    padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
    decoration: ShapeDecoration(color: widget.bg, shape: context.style.shapeOf(context.corners(20))),
    child: AnimatedBuilder(
      animation: _a,
      builder: (context, _) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 0; i < 3; i++)
            Container(
              width: 7,
              height: 7,
              margin: context.insets(const EdgeInsets.symmetric(horizontal: 2)),
              decoration: BoxDecoration(
                color: widget.color.withValues(
                  alpha: 0.35 + 0.65 * (0.5 + 0.5 * math.sin((_a.value - i * 0.18) * 2 * math.pi)).clamp(0, 1),
                ),
                shape: BoxShape.circle,
              ),
            ),
        ],
      ),
    ),
  );
}
