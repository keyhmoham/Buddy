/// App building blocks drawn natively: tabs, a month calendar, a kanban
/// board, a carousel, a stepper, a chat thread, a countdown, a clock, an
/// empty state, avatar groups, pagination and breadcrumbs.
library;

import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:tooti/src/elpian/core/lenient.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/tokens/theme_surface.dart';
import 'data_widgets.dart';
import 'values.dart';

/// The emitter of a node's [event], or null when the node declares no
/// handler for it (as the kit's builders receive it).
typedef KitOn = void Function(String event, Map<String, dynamic> data)? Function(String event);

void fire(KitOn on, String event, Map<String, dynamic> data) => on(event)?.call(event, data);

List<Map<String, dynamic>> kitItems(Object? v, String key) => [
  for (final x in asList(v))
    if (x is Map) asMap(x) else {key: asText(x)},
];

// ── Tabs ────────────────────────────────────────────────────────────────────

/// Tabs: an M3 tab bar over panels (the children, one per tab). Uncontrolled
/// by default; `selected` sets the tab from the program. `change` `{value}`.
class KitTabs extends StatefulWidget {
  const KitTabs({super.key, required this.props, required this.children, required this.on});
  final Map<String, dynamic> props;
  final List<Widget> children;
  final KitOn on;

  @override
  State<KitTabs> createState() => _KitTabsState();
}

class _KitTabsState extends State<KitTabs> with TickerProviderStateMixin {
  TabController? _controller;
  late int _index = asInt(widget.props['selected'], 0);

  List<Map<String, dynamic>> get _tabs => kitItems(widget.props['tabs'] ?? widget.props['items'], 'label');

  void _sync() {
    final n = math.max(1, _tabs.length);
    _index = _index.clamp(0, n - 1);
    if (_controller?.length != n) {
      _controller?.dispose();
      _controller = TabController(length: n, vsync: this, initialIndex: _index)
        ..addListener(() {
          final c = _controller!;
          // Report the new tab as soon as it is chosen, not when it finishes animating.
          if (c.index == _index) return;
          setState(() => _index = c.index);
          fire(widget.on, 'change', {
            'value': c.index,
            'label': _tabs.length > c.index ? asText(_tabs[c.index]['label']) : '',
          });
        });
    }
  }

  @override
  void didUpdateWidget(KitTabs old) {
    super.didUpdateWidget(old);
    final sel = widget.props['selected'];
    if (sel != null && sel != old.props['selected']) {
      _index = asInt(sel, _index);
      _sync();
      _controller!.animateTo(_index.clamp(0, _controller!.length - 1));
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final tabs = _tabs;
    // No tabs to show: draw the first panel rather than a bar out of step
    // with its controller.
    if (tabs.isEmpty) return widget.children.isEmpty ? const SizedBox.shrink() : widget.children.first;
    _sync();
    final secondary = widget.props['variant'] == 'secondary';
    return LayoutBuilder(
      builder: (context, box) {
        final scrollable = !box.maxWidth.isFinite || tabs.length > 4 || asBool(widget.props['scrollable']);
        final bar = TabBar(
          controller: _controller,
          isScrollable: scrollable,
          tabAlignment: scrollable ? TabAlignment.start : null,
          dividerColor: Theme.of(context).colorScheme.outlineVariant.withValues(alpha: .5),
          indicatorSize: secondary ? TabBarIndicatorSize.tab : TabBarIndicatorSize.label,
          tabs: [
            for (final t in tabs)
              Tab(
                height: t['icon'] != null && !secondary ? 64 : 48,
                icon: iconFor(t['icon']) == null
                    ? null
                    : (t['badge'] != null
                          ? Badge(label: Text(asText(t['badge'])), child: Icon(iconFor(t['icon'])))
                          : Icon(iconFor(t['icon']))),
                iconMargin: context.insets(const EdgeInsets.only(bottom: 4)),
                text: asText(t['label']),
              ),
          ],
        );
        final panel = _index < widget.children.length ? widget.children[_index] : const SizedBox.shrink();
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (box.maxWidth.isFinite) bar else SizedBox(width: 360, child: bar),
            SizedBox(height: asSize(widget.props['gap'], 16)),
            AnimatedSwitcher(
              duration: context.motion(260),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, a) => FadeTransition(
                opacity: a,
                child: SlideTransition(
                  position: Tween(begin: const Offset(0.03, 0), end: Offset.zero).animate(a),
                  child: child,
                ),
              ),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: Alignment.topCenter, children: [...previous, ?current]),
              child: KeyedSubtree(key: ValueKey(_index), child: panel),
            ),
          ],
        );
      },
    );
  }
}

// ── Stepper ─────────────────────────────────────────────────────────────────

/// Progress through steps: done (check), current (filled), error, to do;
/// vertical (with subtitles) or horizontal. `select` `{index}`.
class KitStepper extends StatelessWidget {
  const KitStepper({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final steps = kitItems(props['steps'] ?? props['items'], 'title');
    final current = asInt(props['current'], -1);
    String state(int i) {
      final st = steps[i]['state'] ?? steps[i]['status'];
      if (st is String) return st;
      if (current < 0) return 'todo';
      return i < current ? 'done' : (i == current ? 'current' : 'todo');
    }

    Widget dot(int i, double size) {
      final st = state(i);
      final (Color bg, Color fg, Widget child) = switch (st) {
        'done' ||
        'complete' ||
        'completed' => (s.primary, s.onPrimary, Icon(AppIcons.check, size: size * 0.6, color: s.onPrimary)),
        'current' || 'active' => (
          s.primary,
          s.onPrimary,
          Text(
            '${i + 1}',
            style: TextStyle(color: s.onPrimary, fontWeight: context.weight(700)),
          ),
        ),
        'error' || 'failed' => (s.error, s.onError, Icon(AppIcons.circleAlert, size: size * 0.6, color: s.onError)),
        _ => (
          context.surfaceColor(SurfaceRole.inset),
          s.onSurfaceVariant,
          Text(
            '${i + 1}',
            style: TextStyle(color: s.onSurfaceVariant, fontWeight: context.weight(600)),
          ),
        ),
      };
      return InkResponse(
        onTap: on('select') == null ? null : () => fire(on, 'select', {'index': i, 'step': steps[i]}),
        child: AnimatedContainer(
          duration: context.motion(250),
          width: size,
          height: size,
          alignment: Alignment.center,
          decoration: ShapeDecoration(
            color: bg,
            shape: context.style.shapeOf(
              BorderRadius.circular(st == 'current' || st == 'active' ? size * 0.32 : size / 2),
            ),
            shadows: st == 'current' || st == 'active'
                ? [BoxShadow(color: s.primary.withValues(alpha: .35), blurRadius: 0, spreadRadius: 4)]
                : null,
          ),
          child: DefaultTextStyle.merge(
            style: TextStyle(color: fg),
            child: child,
          ),
        ),
      );
    }

    bool doneAt(int i) => ['done', 'complete', 'completed'].contains(state(i));
    return LayoutBuilder(
      builder: (context, box) {
        final horizontal =
            props['orientation'] == 'horizontal' ||
            (props['orientation'] == null && box.maxWidth.isFinite && box.maxWidth > 520 && steps.length <= 6);
        if (horizontal && box.maxWidth.isFinite) {
          return Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              for (var i = 0; i < steps.length; i++)
                Expanded(
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: i == 0
                                ? const SizedBox()
                                : Container(height: 3, color: doneAt(i - 1) ? s.primary : s.outlineVariant),
                          ),
                          dot(i, 32),
                          Expanded(
                            child: i == steps.length - 1
                                ? const SizedBox()
                                : Container(height: 3, color: doneAt(i) ? s.primary : s.outlineVariant),
                          ),
                        ],
                      ),
                      SizedBox(height: context.space(8)),
                      Text(
                        asText(steps[i]['title'] ?? steps[i]['label']),
                        textAlign: TextAlign.center,
                        style: theme.textTheme.labelLarge?.copyWith(
                          fontWeight: state(i) == 'current' ? context.weight(700) : context.weight(500),
                        ),
                      ),
                      if (steps[i]['subtitle'] != null)
                        Text(
                          asText(steps[i]['subtitle']),
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
                        ),
                    ],
                  ),
                ),
            ],
          );
        }
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 0; i < steps.length; i++)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Column(
                      children: [
                        dot(i, 32),
                        if (i < steps.length - 1)
                          Expanded(
                            child: Container(
                              width: 3,
                              margin: context.insets(const EdgeInsets.symmetric(vertical: 4)),
                              decoration: ShapeDecoration(
                                color: doneAt(i) ? s.primary : s.outlineVariant,
                                shape: context.style.shapeOf(context.corners(2)),
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(width: context.space(14)),
                    Flexible(
                      child: Padding(
                        padding: context.insets(const EdgeInsets.only(top: 5, bottom: 18)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              asText(steps[i]['title'] ?? steps[i]['label']),
                              style: theme.textTheme.titleSmall?.copyWith(
                                fontWeight: state(i) == 'current' ? context.weight(700) : context.weight(500),
                              ),
                            ),
                            if (steps[i]['subtitle'] != null || steps[i]['description'] != null)
                              Text(
                                asText(steps[i]['subtitle'] ?? steps[i]['description']),
                                style: theme.textTheme.bodySmall?.copyWith(color: s.onSurfaceVariant),
                              ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    );
  }
}

// ── Small pieces ────────────────────────────────────────────────────────────

/// An empty state: an icon on a tonal rounded square, a title, one line
/// and the action that fills it (`action` event).
class KitEmptyState extends StatelessWidget {
  const KitEmptyState({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final compact = props['size'] == 'compact';
    return Padding(
      padding: context.insets(EdgeInsets.symmetric(vertical: compact ? 12 : 32, horizontal: 16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: compact ? 56 : 80,
            height: compact ? 56 : 80,
            decoration: ShapeDecoration(
              color: ThemeRoles.wellFill(context),
              shape: context.style.shapeOf(BorderRadius.circular(compact ? 20 : 28)),
            ),
            child: Icon(
              iconFor(props['icon']) ?? AppIcons.inbox,
              size: context.iconSize(compact ? 28 : 38),
              color: ThemeRoles.wellInk(context),
            ),
          ),
          SizedBox(height: compact ? context.space(10) : context.space(16)),
          Text(
            asText(props['title'] ?? 'Nothing here yet'),
            textAlign: TextAlign.center,
            style: (compact ? theme.textTheme.titleMedium : theme.textTheme.titleLarge)?.copyWith(
              fontWeight: context.weight(700),
            ),
          ),
          if (props['text'] != null) ...[
            SizedBox(height: context.space(6)),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 360),
              child: Text(
                asText(props['text']),
                textAlign: TextAlign.center,
                style: theme.textTheme.bodyMedium?.copyWith(color: s.onSurfaceVariant),
              ),
            ),
          ],
          if (props['action'] != null) ...[
            SizedBox(height: compact ? context.space(12) : context.space(20)),
            FilledButton.tonalIcon(
              onPressed: on('action') == null ? null : () => fire(on, 'action', {}),
              icon: Icon(iconFor(props['actionIcon']) ?? AppIcons.plus),
              label: Text(asText(props['action'])),
            ),
          ],
        ],
      ),
    );
  }
}

/// Overlapping avatars (`names` or `items: [{name, url}]`), past `max` a
/// "+N" chip.
class KitAvatarGroup extends StatelessWidget {
  const KitAvatarGroup({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    final items = kitItems(props['items'] ?? props['names'] ?? props['people'], 'name');
    final size = asSize(props['size'], 32);
    final max = asCount(props['max'], 4);
    final shown = items.take(max).toList();
    final more = items.length - shown.length;
    final step = size * 0.68;
    final n = shown.length + (more > 0 ? 1 : 0);
    if (n == 0) return const SizedBox.shrink();
    Widget ring(Widget child) => Container(
      padding: context.insets(const EdgeInsets.all(2)),
      decoration: BoxDecoration(color: s.surface, shape: BoxShape.circle),
      child: child,
    );
    return SizedBox(
      width: step * (n - 1) + size + 4,
      height: size + 4,
      child: Stack(
        children: [
          for (var i = 0; i < shown.length; i++)
            Positioned(
              left: step * i,
              child: ring(
                KitAvatar(
                  name: asText(shown[i]['name'] ?? shown[i]['label']),
                  url: looseStr(shown[i]['url']) ?? looseStr(shown[i]['image']),
                  size: size,
                ),
              ),
            ),
          if (more > 0)
            Positioned(
              left: step * shown.length,
              child: ring(
                Container(
                  width: size,
                  height: size,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(color: context.surfaceColor(SurfaceRole.inset), shape: BoxShape.circle),
                  child: Text(
                    '+$more',
                    style: TextStyle(fontSize: size * 0.36, fontWeight: context.weight(700), color: s.onSurfaceVariant),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Page numbers with prev/next; `change` `{value}` (1-based).
class KitPagination extends StatelessWidget {
  const KitPagination({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final pages = math.max(1, asInt(props['pages'] ?? props['total'], 1));
    final page = asInt(props['page'] ?? props['value'], 1).clamp(1, pages);
    final sib = asInt(props['siblings'], 1);
    void go(int n) => fire(on, 'change', {'value': n});
    final nums = <int?>[];
    for (var n = 1; n <= pages; n++) {
      if (n == 1 || n == pages || (n - page).abs() <= sib) {
        nums.add(n);
      } else if (nums.isNotEmpty && nums.last != null) {
        nums.add(null);
      }
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton.filledTonal(
          onPressed: page > 1 ? () => go(page - 1) : null,
          icon: const Icon(AppIcons.chevronBack),
          tooltip: context.l10n.previous,
        ),
        SizedBox(width: context.space(4)),
        for (final n in nums)
          n == null
              ? Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                  child: Text('…', style: theme.textTheme.titleMedium?.copyWith(color: s.onSurfaceVariant)),
                )
              : Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 2)),
                  child: InkResponse(
                    onTap: n == page ? null : () => go(n),
                    radius: 22,
                    child: AnimatedContainer(
                      duration: context.motion(200),
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: ShapeDecoration(
                        color: n == page ? s.primary : Colors.transparent,
                        shape: context.style.shapeOf(BorderRadius.circular(n == page ? 14 : 20)),
                      ),
                      child: Text(
                        '$n',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: n == page ? s.onPrimary : s.onSurface,
                          fontWeight: n == page ? context.weight(700) : context.weight(500),
                        ),
                      ),
                    ),
                  ),
                ),
        SizedBox(width: context.space(4)),
        IconButton.filledTonal(
          onPressed: page < pages ? () => go(page + 1) : null,
          icon: const Icon(AppIcons.chevronForward),
          tooltip: context.l10n.next,
        ),
      ],
    );
  }
}

/// Breadcrumbs: where the person is; earlier crumbs are tappable
/// (`select` `{index, label}`).
class KitBreadcrumbs extends StatelessWidget {
  const KitBreadcrumbs({super.key, required this.props, required this.on});
  final Map<String, dynamic> props;
  final KitOn on;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final s = theme.colorScheme;
    final items = kitItems(props['items'], 'label');
    return Wrap(
      crossAxisAlignment: WrapCrossAlignment.center,
      spacing: context.space(2),
      runSpacing: context.space(4),
      children: [
        for (var i = 0; i < items.length; i++) ...[
          if (i > 0) Icon(AppIcons.chevronForward, size: context.iconSize(18), color: s.onSurfaceVariant),
          i == items.length - 1
              ? Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 4)),
                  child: Text(
                    asText(items[i]['label']),
                    style: theme.textTheme.labelLarge?.copyWith(fontWeight: context.weight(700)),
                  ),
                )
              : InkWell(
                  customBorder: context.style.shapeOf(context.corners(12)),
                  onTap: () => fire(on, 'select', {'index': i, 'label': asText(items[i]['label'])}),
                  child: Padding(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 6, vertical: 4)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (iconFor(items[i]['icon']) != null) ...[
                          Icon(iconFor(items[i]['icon']), size: context.iconSize(16), color: s.primary),
                          SizedBox(width: context.space(4)),
                        ],
                        Text(asText(items[i]['label']), style: theme.textTheme.labelLarge?.copyWith(color: s.primary)),
                      ],
                    ),
                  ),
                ),
        ],
      ],
    );
  }
}
