import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/semantics.dart' show SemanticsRole;

import '../../core/layout/breakpoints.dart';
import '../../core/theme/app_surfaces.dart';
import '../../core/theme/app_text.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/buddy_tokens.dart';
import '../../core/theme/design_language.dart';
import '../../core/theme/design_palette.dart';
import '../../core/theme/liquid_glass_style.dart';
import '../../core/theme/theme_chrome.dart';
import 'design/page_parts.dart' show countLabel;
import 'liquid_glass.dart';

/// The app's signature segmented pill tab control (the same component used by
/// the search feed's Global / Following / People tabs). A rounded container
/// hosts a [TabBar] whose indicator is M3 secondary-container; icons render
/// on wide screens and hide on compact ones. The controller is resolved from
/// the enclosing [DefaultTabController] unless one is passed explicitly.
///
/// On a phone the pill fills the width and its tabs share what is left over;
/// on wide screens it sizes to its tabs. Either way it scrolls horizontally when
/// they overflow, so captions keep their size and every tab stays reachable.
///
/// This is the app's one tab bar style. Screens without a [TabController]
/// pass [selectedIndex] and [onTap] instead; the bar then keeps its own
/// controller and animates to each new selection.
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
  });

  final List<String> labels;
  final List<IconData>? icons;

  /// A number after each caption, smaller and fainter than the caption.
  final List<int>? counts;
  final TabController? controller;
  final bool compact;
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

class _SegmentedTabBarState extends State<SegmentedTabBar>
    with TickerProviderStateMixin {
  TabController? _own;

  /// Uses the given or inherited controller; only a bar with neither owns one.
  TabController _controller(BuildContext context) {
    final given = widget.controller ?? DefaultTabController.maybeOf(context);
    if (given != null) {
      _retire(_own);
      _own = null;
      return given;
    }
    final index =
        (widget.selectedIndex ?? 0).clamp(0, widget.labels.length - 1).toInt();
    final own = _own;
    if (own == null || own.length != widget.labels.length) {
      _retire(own);
      return _own = TabController(
          length: widget.labels.length, initialIndex: index, vsync: this);
    }
    // Never animate during build — chats poll updates unread labels
    // ("All" → "All · 2") and a mid-build animateTo can trip the framework
    // into an ErrorWidget under the filter row.
    if (own.index != index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final live = _own;
        if (live != null && live.index != index && live.length > index) {
          live.animateTo(index);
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
    final scheme = Theme.of(context).colorScheme;
    final tokens = BuddyTokens.maybeOf(context);
    final tabs = _controller(context);
    final labels = widget.labels;
    final icons = widget.icons;
    final compact = widget.compact;
    final w = widget.width ?? (compact ? 320 : 440);
    final base = Theme.of(context).textTheme.labelLarge ?? const TextStyle();
    final selectedStyle = base.copyWith(
      fontSize: AppText.label,
      fontWeight: ThemeChrome.selectedNavWeight(
        context,
        fallback: FontWeight.w700,
      ),
    );
    final unselectedStyle =
        base.copyWith(fontSize: AppText.label, fontWeight: FontWeight.w500);
    final showIcons = icons != null && !compact;
    final counts = widget.counts;
    return Align(
      alignment: widget.alignment,
      child: LayoutBuilder(builder: (context, constraints) {
        final room =
            constraints.hasBoundedWidth ? math.min(w, constraints.maxWidth) : w;
        // The pill takes the size its tabs lay out to, so no width is ever
        // guessed; past the room it stops growing and the tabs scroll.
        final navH = math.min(tokens?.language.denseControlHeight ?? 36, 36.0);
        final barH = navH + 8;
        final iconSz = (tokens?.language.iconSize ?? 22) - 5;
        final liquid = LiquidGlassStyle.enabled(context);
        final indicator = AppFab.tabIndicatorOf(scheme, tokens: tokens);
        // On a phone, and in a pane as narrow as one, the bar runs from edge
        // to edge.
        final fill = constraints.maxWidth < Breakpoints.compact;
        return Container(
          constraints: BoxConstraints(
            minWidth: fill ? constraints.maxWidth : 0,
            maxWidth: fill ? constraints.maxWidth : room,
          ),
          height: barH,
          margin: const EdgeInsets.symmetric(vertical: 4),
          padding: liquid ? null : const EdgeInsets.all(4),
          decoration: liquid ? null : BoxDecoration(
            color: tokens?.control('nav_pill').fill == FillKind.glass
                ? AppSurfaces.overlay(scheme, tokens: tokens)
                : ThemeChrome.isPaper(context)
                    ? scheme.surfaceContainer
                    : AppSurfaces.card(scheme, tokens: tokens),
            borderRadius: context.navPillBorderRadius,
            border: Border.all(
              color: AppSurfaces.cardBorder(scheme).withValues(
                    alpha: tokens?.control('nav_pill').borderAlpha ?? 1,
                  ),
              width: (tokens?.control('nav_pill').borderWidth ?? 0) > 0
                  ? tokens!.control('nav_pill').borderWidth
                  : 1,
            ),
            boxShadow: (tokens?.control('nav_pill').elevation ?? 0) > 0 ||
                    tokens?.language.shadow.alpha != 0
                ? context.themeShadow(accent: scheme.primary)
                : null,
          ),
          child: _glassPill(context, liquid: liquid, child: fill ? _FilledTabs(
            controller: tabs,
            onTap: widget.onTap,
            labels: labels,
            counts: counts,
            height: navH,
            indicator: indicator,
            selectedStyle: selectedStyle.copyWith(
                color: AppFab.tabIndicatorInkOf(scheme)),
            style: unselectedStyle.copyWith(color: context.palette.tabInk),
          ) : TabBar(
            controller: tabs,
            onTap: widget.onTap,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            // Without a divider height Material 3 stretches the bar to all
            // the room it is offered instead of wrapping its tabs.
            dividerHeight: 0,
            indicatorSize: TabBarIndicatorSize.tab,
            indicator: indicator,
            // The press and focus highlight takes the indicator's shape; a
            // bare TabBar draws it as a square-cornered block.
            splashBorderRadius: indicator.borderRadius as BorderRadius?,
            labelColor: AppFab.tabIndicatorInkOf(scheme),
            unselectedLabelColor: context.palette.tabInk,
            labelStyle: selectedStyle,
            unselectedLabelStyle: unselectedStyle,
            tabs: [
              for (var i = 0; i < labels.length; i++)
                Tab(
                  height: navH,
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    if (showIcons && icons.length > i) ...[
                      Icon(icons[i], size: iconSz),
                      const SizedBox(width: 7),
                    ],
                    if (counts != null && counts.length > i && counts[i] > 0)
                      _CountedLabel(labels[i], counts[i])
                    else
                      Text(labels[i]),
                  ]),
                ),
            ],
          )),
        );
      }),
    );
  }

  /// Sky's liquid-glass pill: the track is a [LiquidGlass] (no backdrop blur,
  /// the bar sits in scrolling content) instead of a bordered flat fill.
  Widget _glassPill(
    BuildContext context, {
    required bool liquid,
    required Widget child,
  }) {
    if (!liquid) return child;
    return LiquidGlass(
      shape: RoundedRectangleBorder(borderRadius: context.navPillBorderRadius),
      blur: false,
      child: Padding(padding: const EdgeInsets.all(4), child: child),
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
    required this.indicator,
    required this.style,
    required this.selectedStyle,
    this.onTap,
  });
  final TabController controller;
  final List<String> labels;
  final List<int>? counts;
  final double height;
  final BoxDecoration indicator;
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
  void _reveal({bool jump = false}) =>
      WidgetsBinding.instance.addPostFrameCallback((_) {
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
          duration: jump ? Duration.zero : const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
        );
      });

  @override
  Widget build(BuildContext context) {
    final n = widget.labels.length;
    if (_keys.length != n) _keys = [for (var i = 0; i < n; i++) GlobalKey()];
    final radius = widget.indicator.borderRadius as BorderRadius?;
    return LayoutBuilder(
      builder: (context, box) => ClipRRect(
        borderRadius: radius ?? BorderRadius.zero,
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
                children: [for (var i = 0; i < n; i++) _tab(context, i, radius)],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _tab(BuildContext context, int i, BorderRadius? radius) {
    final on = i == _shown;
    final counts = widget.counts;
    return Semantics(
      key: _keys[i],
      role: SemanticsRole.tab,
      selected: on,
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: radius,
          onTap: () {
            if (widget.controller.index != i) widget.controller.animateTo(i);
            widget.onTap?.call(i);
          },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 180),
            height: widget.height,
            padding: const EdgeInsets.symmetric(horizontal: 7),
            alignment: Alignment.center,
            decoration: widget.indicator.copyWith(
              color: on
                  ? widget.indicator.color
                  : widget.indicator.color?.withValues(alpha: 0),
            ),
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
/// over is shared out equally.
class _ShareRow extends MultiChildRenderObjectWidget {
  const _ShareRow({required this.textDirection, required super.children});

  final TextDirection textDirection;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderShareRow(textDirection);

  @override
  void updateRenderObject(BuildContext context, _RenderShareRow renderObject) =>
      renderObject.textDirection = textDirection;
}

class _ShareRowData extends ContainerBoxParentData<RenderBox> {}

class _RenderShareRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ShareRowData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ShareRowData> {
  _RenderShareRow(this._textDirection);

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
  double computeMinIntrinsicWidth(double height) =>
      _sum((c) => c.getMaxIntrinsicWidth(height));

  @override
  double computeMaxIntrinsicWidth(double height) =>
      computeMinIntrinsicWidth(height);

  double _tallest(double Function(RenderBox child) of) {
    var tallest = 0.0;
    for (var c = firstChild; c != null; c = childAfter(c)) {
      tallest = math.max(tallest, of(c));
    }
    return tallest;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _tallest((c) => c.getMinIntrinsicHeight(double.infinity));

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _tallest((c) => c.getMaxIntrinsicHeight(double.infinity));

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
    final width = constraints.constrainWidth(
      math.max(constraints.minWidth, wanted),
    );
    final extra = childCount == 0
        ? 0.0
        : math.max(0.0, width - wanted) / childCount;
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
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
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
          style: const TextStyle(fontSize: AppText.small),
        ),
      ],
    ),
  );
}

/// One of a few values, chosen on a [SegmentedTabBar] as wide as its page.
class SegmentedChoice<T> extends StatelessWidget {
  const SegmentedChoice({
    super.key,
    required this.choices,
    required this.value,
    required this.onChanged,
  });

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
