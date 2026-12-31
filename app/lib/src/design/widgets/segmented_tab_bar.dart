import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../layout/breakpoints.dart';
import '../theme/theme_chrome.dart';
import '../tokens/theme_surface.dart';
import 'corner_clip.dart';
import 'page_metrics.dart';

/// The app's one tab bar, for a [TabController] or, with [selectedIndex] and
/// [onTap], without one: the bar then keeps its own and moves to each new
/// choice. Whether its tabs stand in a pill, on the page or over a line is
/// the theme's to say.
///
/// On a phone the bar fills the width and its tabs share what is left over; on
/// wide screens it is as wide as its tabs. Either way it scrolls when they
/// overflow, so captions keep their size and every tab stays in reach.
class SegmentedTabBar extends StatefulWidget {
  const SegmentedTabBar({
    super.key,
    required this.labels,
    this.icons,
    this.counts,
    this.controller,
    this.compact = false,
    this.alignment = Alignment.center,
    this.width,
    this.selectedIndex,
    this.onTap,
    this.even = false,
  });

  final List<String> labels;
  final List<IconData>? icons;

  /// A number after each caption, smaller and fainter than the caption.
  final List<int>? counts;
  final TabController? controller;
  final bool compact;

  /// Two or three short choices as wide as their card: equal parts in a groove, and the mark slides between them.
  final bool even;
  final AlignmentGeometry alignment;

  /// The widest the pill may grow before its tabs scroll.
  final double? width;

  /// The selected tab when neither [controller] nor an enclosing
  /// [DefaultTabController] drives the bar.
  final int? selectedIndex;
  final ValueChanged<int>? onTap;

  @override
  State<SegmentedTabBar> createState() => _SegmentedTabBarState();
}

class _SegmentedTabBarState extends State<SegmentedTabBar> with TickerProviderStateMixin {
  TabController? _own;

  /// Uses the given or inherited controller; only a bar with neither owns one.
  TabController _controller(BuildContext context) {
    final given = widget.controller ?? DefaultTabController.maybeOf(context);
    if (given != null) {
      _retire(_own);
      _own = null;
      return given;
    }
    final index = (widget.selectedIndex ?? 0).clamp(0, widget.labels.length - 1).toInt();
    final own = _own;
    if (own == null || own.length != widget.labels.length) {
      _retire(own);
      return _own = TabController(length: widget.labels.length, initialIndex: index, vsync: this);
    }
    // Never animate during build — chats poll updates unread labels
    // ("All" → "All · 2") and a mid-build animateTo can trip the framework
    // into an ErrorWidget under the filter row.
    if (own.index != index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final live = _own;
        if (live != null && live.index != index && live.length > index) {
          live.animateTo(index, duration: context.motion(260), curve: Curves.easeOutCubic);
        }
      });
    }
    return own;
  }

  /// Disposes a replaced controller once the tab bar has let go of it.
  void _retire(TabController? old) {
    if (old == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => old.dispose());
  }

  @override
  void dispose() {
    _own?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final style = context.style, p = style.palette;
    final look = style(ControlProps.tabs);
    final underline = look == TabsLook.underline;
    final tabs = _controller(context);
    final labels = widget.labels;
    final icons = widget.icons;
    final compact = widget.compact;
    final w = widget.width ?? (compact ? 320 : 440);
    final base = Theme.of(context).textTheme.labelLarge ?? const TextStyle();
    final chosen = base.copyWith(
      fontWeight: fontWeight(style(TextProps.titleWeight)),
      color: underline ? p.accentText : p.onSoft,
    );
    final other = base.copyWith(fontWeight: fontWeight(style(TextProps.mediumWeight)), color: p.tabInk);
    final showIcons = icons != null && !compact;
    final counts = widget.counts;
    final height = style(SizeProps.tabs);
    final shape = style.shape(style(ShapeProps.tabs));
    // The mark of the chosen tab. The press and focus highlight takes its
    // corners; a bare TabBar draws it as a square-cornered block.
    final corners = underline ? BorderRadius.zero : BorderRadius.circular(style(ShapeProps.tabs));
    final mark = underline
        ? ShapeDecoration(
            shape: Border(
              bottom: BorderSide(color: p.accent, width: style(ShapeProps.focusLine).clamp(2, 4).toDouble()),
            ),
          )
        : ShapeDecoration(color: p.soft, shape: shape);
    if (widget.even && !underline) {
      return _EvenTabs(controller: tabs, labels: labels, height: height, style: other, onTap: widget.onTap);
    }
    final (track, inset) = switch (look) {
      TabsLook.pill => (
        ShapeDecoration(
          color: context.surfaceColor(SurfaceRole.card),
          shape: style.shape(style(ShapeProps.tabs), side: style.line(ShapeProps.cardLine)),
          shadows: style.shadow(SurfaceProps.cardShadow),
        ),
        context.insets(const EdgeInsets.all(4)),
      ),
      TabsLook.separate => (null, context.insets(const EdgeInsets.symmetric(vertical: 4))),
      TabsLook.underline => (
        ShapeDecoration(
          shape: Border(bottom: BorderSide(color: p.divider)),
        ),
        context.insets(const EdgeInsets.only(top: 8)),
      ),
    };
    return Align(
      alignment: widget.alignment,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final room = constraints.hasBoundedWidth ? math.min(w, constraints.maxWidth) : w;
          // The bar takes the size its tabs lay out to, so no width is ever
          // guessed; past the room it stops growing and the tabs scroll. On a
          // phone, and in a pane as narrow as one, it runs from edge to edge.
          final fill = constraints.maxWidth < Breakpoints.compact;
          return Container(
            constraints: BoxConstraints(
              minWidth: fill ? constraints.maxWidth : 0,
              maxWidth: fill ? constraints.maxWidth : room,
            ),
            height: height + 8,
            margin: context.insets(const EdgeInsets.symmetric(vertical: 4)),
            padding: inset,
            decoration: track,
            child: fill
                ? _FilledTabs(
                    controller: tabs,
                    onTap: widget.onTap,
                    labels: labels,
                    counts: counts,
                    height: height,
                    mark: mark,
                    corners: corners,
                    selectedStyle: chosen,
                    style: other,
                  )
                : TabBar(
                    controller: tabs,
                    onTap: widget.onTap,
                    isScrollable: true,
                    tabAlignment: TabAlignment.start,
                    // Without a divider height Material 3 stretches the bar to
                    // all the room it is offered instead of wrapping its tabs.
                    dividerHeight: 0,
                    indicatorSize: TabBarIndicatorSize.tab,
                    indicator: mark,
                    splashBorderRadius: corners,
                    labelColor: chosen.color,
                    unselectedLabelColor: other.color,
                    labelStyle: chosen,
                    unselectedLabelStyle: other,
                    tabs: [
                      for (var i = 0; i < labels.length; i++)
                        Tab(
                          height: height,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (showIcons && icons.length > i) ...[
                                Icon(icons[i], size: context.iconSize(17)),
                                SizedBox(width: context.space(7)),
                              ],
                              if (counts != null && counts.length > i && counts[i] > 0)
                                _CountedLabel(labels[i], counts[i])
                              else
                                Text(labels[i]),
                            ],
                          ),
                        ),
                    ],
                  ),
          );
        },
      ),
    );
  }
}

/// See [SegmentedTabBar.even].
class _EvenTabs extends StatelessWidget {
  const _EvenTabs({
    required this.controller,
    required this.labels,
    required this.height,
    required this.style,
    this.onTap,
  });
  final TabController controller;
  final List<String> labels;
  final double height;
  final TextStyle style;
  final ValueChanged<int>? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette, dark = Theme.of(context).brightness == Brightness.dark;
    final corner = context.style(ShapeProps.tabs);
    final chosen = style.copyWith(fontWeight: context.weight(700), color: dark ? p.ink : p.accentText);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      role: SemanticsRole.tabBar,
      child: DecoratedBox(
        decoration: ShapeDecoration(color: context.surfaceColor(SurfaceRole.inset), shape: context.style.shape(corner)),
        child: Padding(
          padding: context.insets(const EdgeInsets.all(4)),
          child: AnimatedBuilder(
            animation: controller.animation!,
            builder: (context, _) {
              final at = controller.animation!.value.clamp(0, labels.length - 1).toDouble();
              return Stack(
                children: [
                  Positioned.fill(
                    child: Align(
                      alignment: AlignmentDirectional(labels.length < 2 ? 0 : 2 * at / (labels.length - 1) - 1, 0),
                      child: FractionallySizedBox(
                        widthFactor: 1 / labels.length,
                        heightFactor: 1,
                        child: DecoratedBox(
                          decoration: ShapeDecoration(
                            color: dark ? Color.alphaBlend(p.accent.withValues(alpha: .36), p.card) : p.card,
                            shape: context.style.shape(corner),
                            shadows: [
                              BoxShadow(
                                color: Colors.black.withValues(alpha: dark ? .3 : .1),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                  Row(
                    children: [
                      for (final (i, label) in labels.indexed)
                        Expanded(
                          child: Semantics(
                            role: SemanticsRole.tab,
                            selected: controller.index == i,
                            child: Material(
                              color: Colors.transparent,
                              child: InkWell(
                                customBorder: context.style.shape(corner),
                                onTap: () {
                                  if (controller.index != i) {
                                    controller.animateTo(i, duration: context.motion(260), curve: Curves.easeOutCubic);
                                  }
                                  onTap?.call(i);
                                },
                                child: SizedBox(
                                  height: math.max(height, 40),
                                  child: Center(
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        style: TextStyle.lerp(style, chosen, (1 - (at - i).abs()).clamp(0, 1)),
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Tabs side by side: each as wide as its caption, with the room left over
/// shared out equally. They scroll once the captions alone are too wide.
class _FilledTabs extends StatefulWidget {
  const _FilledTabs({
    required this.controller,
    required this.labels,
    required this.counts,
    required this.height,
    required this.mark,
    required this.corners,
    required this.style,
    required this.selectedStyle,
    this.onTap,
  });
  final TabController controller;
  final List<String> labels;
  final List<int>? counts;
  final double height;

  /// What marks the chosen tab, and the corners of a tab.
  final ShapeDecoration mark;
  final BorderRadius corners;
  final TextStyle style, selectedStyle;
  final ValueChanged<int>? onTap;

  @override
  State<_FilledTabs> createState() => _FilledTabsState();
}

class _FilledTabsState extends State<_FilledTabs> {
  List<GlobalKey> _keys = const [];
  int _shown = 0;

  @override
  void initState() {
    super.initState();
    _shown = widget.controller.index;
    widget.controller.addListener(_moved);
    _reveal(jump: true);
  }

  @override
  void didUpdateWidget(_FilledTabs old) {
    super.didUpdateWidget(old);
    if (old.controller == widget.controller) return;
    old.controller.removeListener(_moved);
    widget.controller.addListener(_moved);
    _shown = widget.controller.index;
    _reveal(jump: true);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_moved);
    super.dispose();
  }

  void _moved() {
    if (!mounted || widget.controller.index == _shown) return;
    setState(() => _shown = widget.controller.index);
    _reveal();
  }

  /// Scrolls the chosen tab into view when the tabs are wider than the page.
  void _reveal({bool jump = false}) => WidgetsBinding.instance.addPostFrameCallback((_) {
    if (!mounted || _shown >= _keys.length) return;
    final tab = _keys[_shown].currentContext;
    if (tab == null) return;
    final strip = Scrollable.maybeOf(tab, axis: Axis.horizontal);
    final box = tab.findRenderObject();
    if (strip == null || box == null) return;
    // Only this strip moves, never the page around it.
    strip.position.ensureVisible(
      box,
      alignment: .5,
      duration: jump ? Duration.zero : context.motion(220),
      curve: Curves.easeOutCubic,
    );
  });

  @override
  Widget build(BuildContext context) {
    final n = widget.labels.length;
    if (_keys.length != n) _keys = [for (var i = 0; i < n; i++) GlobalKey()];
    return LayoutBuilder(
      builder: (context, box) => CornerClip(
        corners: widget.corners,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: ConstrainedBox(
            constraints: BoxConstraints(minWidth: box.maxWidth),
            child: Semantics(
              container: true,
              explicitChildNodes: true,
              role: SemanticsRole.tabBar,
              child: _ShareRow(
                textDirection: Directionality.of(context),
                at: widget.controller.animation!,
                mark: widget.mark,
                children: [for (var i = 0; i < n; i++) _tab(context, i)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i) {
    final on = i == _shown;
    final counts = widget.counts;
    return Semantics(
      key: _keys[i],
      role: SemanticsRole.tab,
      selected: on,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          customBorder: context.style.shapeOf(widget.corners),
          onTap: () {
            if (widget.controller.index != i) {
              widget.controller.animateTo(i, duration: context.motion(260), curve: Curves.easeOutCubic);
            }
            widget.onTap?.call(i);
          },
          child: Container(
            height: widget.height,
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 7)),
            alignment: Alignment.center,
            child: DefaultTextStyle(
              style: on ? widget.selectedStyle : widget.style,
              maxLines: 1,
              softWrap: false,
              child: counts != null && counts.length > i && counts[i] > 0
                  ? _CountedLabel(widget.labels[i], counts[i])
                  : Text(widget.labels[i]),
            ),
          ),
        ),
      ),
    );
  }
}

/// Children side by side, each as wide as it asks to be; the room that is left
/// over is shared out equally. The [mark] lies under the one [at] stands at and
/// slides, growing and shrinking, on the way to the next.
class _ShareRow extends MultiChildRenderObjectWidget {
  const _ShareRow({required this.textDirection, required this.at, required this.mark, required super.children});

  final TextDirection textDirection;
  final Animation<double> at;
  final Decoration mark;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderShareRow(textDirection, at, mark);

  @override
  void updateRenderObject(BuildContext context, _RenderShareRow renderObject) => renderObject
    ..textDirection = textDirection
    ..at = at
    ..mark = mark;
}

class _ShareRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderShareRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ShareRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ShareRowData> {
  _RenderShareRow(this._textDirection, this._at, this._mark);

  Animation<double> _at;
  set at(Animation<double> value) {
    if (_at == value) return;
    if (attached) _at.removeListener(markNeedsPaint);
    _at = value;
    if (attached) _at.addListener(markNeedsPaint);
    markNeedsPaint();
  }

  Decoration _mark;
  BoxPainter? _painter;
  set mark(Decoration value) {
    if (_mark == value) return;
    _mark = value;
    _painter?.dispose();
    _painter = null;
    markNeedsPaint();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _at.addListener(markNeedsPaint);
  }

  @override
  void detach() {
    _at.removeListener(markNeedsPaint);
    super.detach();
  }

  @override
  void dispose() {
    _painter?.dispose();
    super.dispose();
  }

  TextDirection _textDirection;
  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ShareRowData) child.parentData = _ShareRowData();
  }

  double _sum(double Function(RenderBox child) of) {
    var sum = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      sum += of(c);
    }
    return sum;
  }

  @override
  double computeMinIntrinsicWidth(double height) => _sum((c) => c.getMaxIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) => computeMinIntrinsicWidth(height);

  double _tallest(double Function(RenderBox child) of) {
    var tallest = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      tallest = math.max(tallest, of(c));
    }
    return tallest;
  }

  @override
  double computeMinIntrinsicHeight(double width) => _tallest((c) => c.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) => _tallest((c) => c.getMaxIntrinsicHeight(double.infinity));

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      math.max(constraints.minWidth, computeMinIntrinsicWidth(double.infinity)),
      _tallest((c) => c.getMaxIntrinsicHeight(double.infinity)),
    ),
  );

  @override
  void performLayout() {
    final wanted = computeMinIntrinsicWidth(double.infinity);
    final width = constraints.constrainWidth(math.max(constraints.minWidth, wanted));
    final extra = childCount == 0 ? 0.0 : math.max(0.0, width - wanted) / childCount;
    var height = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      c.layout(
        BoxConstraints(
          minWidth: c.getMaxIntrinsicWidth(double.infinity) + extra,
          maxWidth: c.getMaxIntrinsicWidth(double.infinity) + extra,
          maxHeight: constraints.maxHeight,
        ),
        parentUsesSize: true,
      );
      height = math.max(height, c.size.height);
    }
    size = constraints.constrain(Size(width, height));
    var x = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      (c.parentData! as _ShareRowData).offset = Offset(
        _textDirection == TextDirection.rtl ? size.width - x - c.size.width : x,
        0,
      );
      x += c.size.width;
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);

  @override
  void paint(PaintingContext context, Offset offset) {
    if (childCount > 0) {
      final at = _at.value.clamp(0, childCount - 1).toDouble();
      final tabs = [for (final c in getChildrenAsList()) (c.parentData! as _ShareRowData).offset & c.size];
      final under = Rect.lerp(tabs[at.floor()], tabs[at.ceil()], at - at.floor())!;
      (_painter ??= _mark.createBoxPainter(markNeedsPaint)).paint(
        context.canvas,
        offset + under.topLeft,
        ImageConfiguration(size: under.size, textDirection: _textDirection),
      );
    }
    defaultPaint(context, offset);
  }
}

/// "Caption 12": the number is a size smaller than its caption.
class _CountedLabel extends StatelessWidget {
  const _CountedLabel(this.label, this.count);

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: [
        TextSpan(text: '$label '),
        TextSpan(
          text: countLabel(context, count),
          style: TextStyle(fontSize: context.text.small),
        ),
      ],
    ),
  );
}

/// One of a few values, chosen on a [SegmentedTabBar] as wide as its page.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({super.key, required this.choices, required this.value, required this.onChanged});

  /// Each value with its caption, in order.
  final Map<T, String> choices;
  final T value;
  final ValueChanged<T>? onChanged;

  @override
  Widget build(BuildContext context) {
    final values = [...choices.keys];
    // In a wide page it starts where its title does, no wider than on a phone.
    return Align(
      alignment: AlignmentDirectional.centerStart,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: SegmentedTabBar(
          labels: [...choices.values],
          width: double.infinity,
          selectedIndex: values.indexOf(value),
          onTap: onChanged == null ? null : (i) => onChanged!(values[i]),
        ),
      ),
    );
  }
}
