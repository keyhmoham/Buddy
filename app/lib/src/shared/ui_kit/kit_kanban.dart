import 'package:buddy/src/elpian/core/lenient.dart';
import 'package:flutter/material.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/app_shape.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import 'data_widgets.dart';
import 'palette.dart';
import 'values.dart';
import 'app_widgets.dart';

class _CardRef {
  const _CardRef(this.column, this.index, this.card);
  final int column, index;
  final Map<String, dynamic> card;
}

/// A kanban board: columns of cards; a long press drags a card to another
/// column (`move` `{card, from, to, index}` — the program moves it).
/// `select` `{column, index, card}` on a tap.
class KitKanban extends StatefulWidget {
  const KitKanban({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  State<KitKanban> createState() => _KitKanbanState();
}

class _KitKanbanState extends State<KitKanban> {
  int? _over;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final columns = asRows(widget.props['columns']);
    final colW = asDouble(widget.props['columnWidth'], 280);
    final canMove = widget.on('move') != null && asBool(widget.props['draggable'], true);

    Widget card(int c, int i, Map<String, dynamic> m, {bool feedback = false}) {
      final tags = kitItems(m['tags'], 'text');
      final color = p.parse(m['color'] ?? m['status'] ?? m['priority']);
      final body = Container(
        width: colW - 24,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: s.surface,
          borderRadius: AppShape.borderRadius(context, 16),
          border: color == null ? null : BorderDirectional(start: BorderSide(color: color, width: 4)),
          boxShadow: feedback ? const [BoxShadow(color: Color(0x33000000), blurRadius: 16, offset: Offset(0, 6))] : null,
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Text(asText(m['title'] ?? m['label']), style: theme.textTheme.titleSmall),
          if (m['subtitle'] != null || m['description'] != null)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(asText(m['subtitle'] ?? m['description']), maxLines: 3, overflow: TextOverflow.ellipsis, style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant)),
            ),
          if (tags.isNotEmpty) ...[
            const SizedBox(height: 8),
            Wrap(spacing: 6, runSpacing: 6, children: [
              for (final t in tags) Pill(text: asText(t['text'] ?? t['label']), color: p.parse(t['color'] ?? t['status']) ?? p.accent, dot: t['status'] != null),
            ]),
          ],
          if (m['assignee'] != null || m['due'] != null) ...[
            const SizedBox(height: 8),
            Row(children: [
              if (m['due'] != null) ...[
                Icon(AppIcons.clock, size: 14, color: s.onSurfaceVariant),
                const SizedBox(width: 4),
                Text(asText(m['due']), style: theme.textTheme.labelSmall?.copyWith(color: s.onSurfaceVariant)),
              ],
              const Spacer(),
              if (m['assignee'] != null) KitAvatar(name: asText(m['assignee']), url: looseStr(m['avatar']), size: 24),
            ]),
          ],
        ]),
      );
      if (feedback) return Material(type: MaterialType.transparency, child: body);
      final tappable = Material(
        color: Colors.transparent,
        borderRadius: AppShape.borderRadius(context, 16),
        child: InkWell(
          borderRadius: AppShape.borderRadius(context, 16),
          onTap: () => fire(widget.on, 'select', {'column': c, 'index': i, 'card': m, 'columnId': columns[c]['id'] ?? columns[c]['title']}),
          child: body,
        ),
      );
      if (!canMove) return tappable;
      return LongPressDraggable<_CardRef>(
        data: _CardRef(c, i, m),
        feedback: Transform.rotate(angle: -0.03, child: card(c, i, m, feedback: true)),
        childWhenDragging: Opacity(opacity: 0.35, child: body),
        child: tappable,
      );
    }

    Widget column(int c) {
      final col = columns[c];
      final cards = asRows(col['cards'] ?? col['items']);
      final color = p.parse(col['color']) ?? p.series(c % VizPalette.maxSeries);
      final content = AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        width: colW,
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: _over == c ? ThemeRoles.selectedFill(context) : context.surfaceColor(SurfaceRole.inset),
          borderRadius: AppShape.borderRadius(context, AppShape.inner),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
          Row(children: [
            Container(width: 10, height: 10, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            const SizedBox(width: 8),
            Expanded(child: Text(asText(col['title'] ?? col['label']), style: theme.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700))),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: context.surfaceColor(SurfaceRole.inset), borderRadius: BorderRadius.circular(12)),
              child: Text('${cards.length}', style: theme.textTheme.labelMedium),
            ),
          ]),
          const SizedBox(height: 10),
          for (var i = 0; i < cards.length; i++) Padding(padding: const EdgeInsets.only(bottom: 8), child: card(c, i, cards[i])),
          if (cards.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 16),
              child: Center(child: Text(asText(widget.props['emptyText'] ?? 'No cards'), style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant))),
            ),
        ]),
      );
      if (!canMove) return content;
      return DragTarget<_CardRef>(
        onWillAcceptWithDetails: (d) {
          setState(() => _over = c);
          return d.data.column != c;
        },
        onLeave: (_) => setState(() => _over = null),
        onAcceptWithDetails: (d) {
          setState(() => _over = null);
          fire(widget.on, 'move', {
            'card': d.data.card,
            'from': d.data.column,
            'to': c,
            'index': cards.length,
            'fromId': columns[d.data.column]['id'] ?? columns[d.data.column]['title'],
            'toId': col['id'] ?? col['title'],
          });
        },
        builder: (context, _, __) => content,
      );
    }

    final row = Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (var c = 0; c < columns.length; c++) ...[if (c > 0) const SizedBox(width: 12), column(c)],
    ]);
    return LayoutBuilder(
        builder: (context, box) => box.maxWidth.isFinite ? SingleChildScrollView(scrollDirection: Axis.horizontal, child: row) : row);
  }
}
