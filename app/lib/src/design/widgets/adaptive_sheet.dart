import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';

import '../theme/shapes.dart';
import '../theme/style_context.dart';
import 'corner_clip.dart';

/// The share of the screen a bottom sheet settles at when it is not full
/// screen: two thirds.
const double kSheetDetent = 2 / 3;

/// Paints the sheet's surface (glass, an opaque bezel, ...) around [content]
/// with its top corners rounded by [radius]. The radius shrinks to zero as the
/// sheet reaches full screen, so the corners are sharp there, as on a native
/// Android Material sheet.
typedef SheetSurfaceBuilder = Widget Function(BuildContext context, BorderRadius radius, Widget content);

/// Live state of the sheet the context sits in. Content can listen to adapt
/// itself to the sheet's height (a header that grows, a toolbar that appears
/// only at full screen, ...).
class AdaptiveSheetMetrics extends InheritedWidget {
  const AdaptiveSheetMetrics({super.key, required this.fullness, required this.expandable, required super.child});

  /// 0 while the sheet is at or below its 2/3 detent, 1 at full screen.
  final ValueListenable<double> fullness;

  /// Whether the sheet can be dragged between 2/3 and full screen. A sheet
  /// whose content is shorter than 2/3 of the screen just hugs it.
  final ValueListenable<bool> expandable;

  static AdaptiveSheetMetrics? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdaptiveSheetMetrics>();

  @override
  bool updateShouldNotify(AdaptiveSheetMetrics oldWidget) =>
      fullness != oldWidget.fullness || expandable != oldWidget.expandable;
}

/// Opens a bottom sheet with the app's one shared behaviour.
///
/// * A sheet whose content is taller than 2/3 of the screen (or that sets
///   [alwaysExpandable]) opens at [initialExtent] (full screen by default)
///   and can be dragged to 2/3 of the screen, back to full screen, or down to
///   close. Releasing between those stops snaps to the nearest, flicks go to
///   the next one in the flick's direction.
/// * While it travels toward full screen the top corners straighten and the
///   content gains the status-bar inset, so a full-screen sheet fills the
///   corners and clears the status bar.
/// * A shorter sheet hugs its content and is only dragged down to close.
/// * Content is laid out at the sheet's current height, so lists and panes
///   follow it as it moves; read [AdaptiveSheetMetrics] to adapt further.
Future<T?> showAdaptiveSheet<T>(
  BuildContext context, {
  required Widget body,
  required SheetSurfaceBuilder surface,
  Widget? handle,
  double cornerRadius = 28,
  double initialExtent = 1,
  bool alwaysExpandable = false,
  bool dragFromContent = true,
  bool aboveKeyboard = false,
  bool isDismissible = true,
  Color? barrierColor,
  double maxWidth = double.infinity,
}) {
  // A sheet belongs to the whole screen, never to the pane or tab that opened
  // it, so it goes on the root navigator.
  final navigator = Navigator.of(context, rootNavigator: true);
  return navigator.push(
    adaptiveSheetRoute<T>(
      context,
      themes: InheritedTheme.capture(from: context, to: navigator.context),
      body: body,
      surface: surface,
      handle: handle,
      cornerRadius: cornerRadius,
      initialExtent: initialExtent,
      alwaysExpandable: alwaysExpandable,
      dragFromContent: dragFromContent,
      aboveKeyboard: aboveKeyboard,
      isDismissible: isDismissible,
      barrierColor: barrierColor,
      maxWidth: maxWidth,
    ),
  );
}

/// The route of [showAdaptiveSheet], for a page that is one ([settings]).
Route<T> adaptiveSheetRoute<T>(
  BuildContext context, {
  required Widget body,
  required SheetSurfaceBuilder surface,
  RouteSettings? settings,
  CapturedThemes? themes,
  Widget? handle,
  double cornerRadius = 28,
  double initialExtent = 1,
  bool alwaysExpandable = false,
  bool dragFromContent = true,
  bool aboveKeyboard = false,
  bool isDismissible = true,
  Color? barrierColor,
  double maxWidth = double.infinity,
}) {
  final words = MaterialLocalizations.of(context);
  return ModalBottomSheetRoute<T>(
    settings: settings,
    capturedThemes: themes,
    barrierLabel: words.scrimLabel,
    barrierOnTapHint: words.scrimOnTapHint(words.bottomSheetLabel),
    modalBarrierColor: barrierColor ?? Theme.of(context).bottomSheetTheme.modalBarrierColor,
    backgroundColor: Colors.transparent,
    elevation: 0,
    showDragHandle: false,
    isScrollControlled: true,
    // Dragging is the sheet's own (it has three resting places).
    enableDrag: false,
    isDismissible: isDismissible,
    constraints: BoxConstraints(maxWidth: maxWidth),
    // It handles the status bar itself: it needs the full height to reach the
    // top edge.
    builder: (_) => AdaptiveSheet(
      body: body,
      surface: surface,
      handle: handle,
      cornerRadius: cornerRadius,
      initialExtent: initialExtent,
      alwaysExpandable: alwaysExpandable,
      dragFromContent: dragFromContent,
      aboveKeyboard: aboveKeyboard,
    ),
  );
}

class AdaptiveSheet extends StatefulWidget {
  const AdaptiveSheet({
    super.key,
    required this.body,
    required this.surface,
    this.handle,
    this.cornerRadius = 28,
    this.initialExtent = 1,
    this.alwaysExpandable = false,
    this.dragFromContent = true,
    this.aboveKeyboard = false,
  });

  final Widget body;
  final SheetSurfaceBuilder surface;

  /// Drag handle drawn at the top of the sheet. It always drags the sheet.
  final Widget? handle;
  final double cornerRadius;

  /// Where the sheet opens, from [kSheetDetent] to 1 (full screen).
  final double initialExtent;
  final bool alwaysExpandable;

  /// Whether touching the body drags the sheet too. Off for bodies that are
  /// touched themselves (a remote screen); then only the handle drags.
  final bool dragFromContent;

  /// Whether the body ends where the keyboard begins. Off for bodies that make
  /// room for the keyboard themselves.
  final bool aboveKeyboard;

  @override
  State<AdaptiveSheet> createState() => _AdaptiveSheetState();
}

class _AdaptiveSheetState extends State<AdaptiveSheet> with SingleTickerProviderStateMixin {
  /// Where the sheet is, 0..1. In an expandable sheet 1 is full screen,
  /// [kSheetDetent] two thirds and anything below it is the sheet being
  /// pulled down to close. In a hugging sheet 1 is rest and 0 is gone.
  late final ValueNotifier<double> _pos;
  late final ValueNotifier<bool> _expandable;
  final ValueNotifier<double> _fullness = ValueNotifier(1);
  late final AnimationController _anim;
  final _boxKey = GlobalKey();
  bool _handoff = false;

  @override
  void initState() {
    super.initState();
    _pos = ValueNotifier(widget.initialExtent.clamp(kSheetDetent, 1.0));
    _expandable = ValueNotifier(widget.alwaysExpandable);
    _anim = AnimationController(vsync: this);
    _pos.addListener(_syncFullness);
    _expandable.addListener(_syncFullness);
    _syncFullness();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _anim.duration = context.motion(240);
  }

  @override
  void dispose() {
    _anim.dispose();
    _pos.dispose();
    _expandable.dispose();
    _fullness.dispose();
    super.dispose();
  }

  void _syncFullness() {
    _fullness.value = _expandable.value ? _fullnessOf(math.max(_pos.value, kSheetDetent)) : 0;
  }

  /// 0 until the sheet is within a hand's width of the top, then 1 at the top.
  static double _fullnessOf(double extent) {
    final t = ((extent - .84) / .16).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  double get _screenHeight => MediaQuery.sizeOf(context).height;

  /// The distance one full unit of [_pos] covers.
  double get _reference {
    if (_expandable.value) return _screenHeight;
    final box = _boxKey.currentContext?.findRenderObject();
    final height = box is _RenderSheetBox ? box.restHeight : 0.0;
    return math.max(1, height > 0 ? height : _screenHeight * kSheetDetent);
  }

  void _dragStart() => _anim.stop();

  void _dragUpdate(double dy) {
    _pos.value = (_pos.value - dy / _reference).clamp(0.0, 1.0);
  }

  void _dragEnd(double velocity) => _settle(velocity);

  /// Moves to the resting place the release points at.
  void _settle(double velocity) {
    final pos = _pos.value;
    final fast = velocity.abs() > 700;
    final down = velocity > 0;
    late final double target;
    if (_expandable.value) {
      const stops = [0.0, kSheetDetent, 1.0];
      if (fast) {
        // The next stop in the flick's direction.
        if (down) {
          target = pos > kSheetDetent + .02 ? kSheetDetent : 0;
        } else {
          target = pos < kSheetDetent - .02 ? kSheetDetent : 1;
        }
      } else {
        final projected = pos - velocity * .08 / _screenHeight;
        target = stops.reduce((a, b) => (a - projected).abs() <= (b - projected).abs() ? a : b);
      }
    } else {
      target = (fast ? !down : pos > .62) ? 1 : 0;
    }
    if (target == 0) {
      // Keep the sheet where the finger left it: the route slides it away.
      Navigator.of(context).maybePop();
      return;
    }
    final from = pos;
    _anim
      ..removeListener(_tick)
      ..reset();
    _tweenFrom = from;
    _tweenTo = target;
    _anim
      ..addListener(_tick)
      ..forward();
  }

  double _tweenFrom = 1;
  double _tweenTo = 1;

  void _tick() {
    final t = Curves.easeOutCubic.transform(_anim.value);
    _pos.value = _tweenFrom + (_tweenTo - _tweenFrom) * t;
  }

  bool _onScroll(ScrollNotification n) {
    if (!widget.dragFromContent || n.metrics.axis != Axis.vertical) {
      return false;
    }
    // A list pulled down past its top hands the pull to the sheet.
    if (n is OverscrollNotification && n.dragDetails != null && n.overscroll < 0) {
      if (!_handoff) {
        _handoff = true;
        _anim.stop();
      }
      _dragUpdate(-n.overscroll);
    } else if (n is ScrollEndNotification && _handoff) {
      _handoff = false;
      _settle(n.dragDetails?.primaryVelocity ?? 0);
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    // From the window itself: the modal route tells its sheet that there is no
    // status bar. The size is read so that a turned screen is noticed.
    MediaQuery.sizeOf(context);
    final safeTop = MediaQueryData.fromView(View.of(context)).padding.top;
    final keyboard = widget.aboveKeyboard ? MediaQuery.viewInsetsOf(context).bottom : 0.0;
    final body = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: widget.aboveKeyboard,
        child: Builder(
          builder: (context) => MediaQuery.removePadding(context: context, removeTop: true, child: widget.body),
        ),
      ),
    );
    final content = AnimatedBuilder(
      animation: Listenable.merge([_pos, _expandable]),
      builder: (context, _) {
        final expandable = _expandable.value;
        final t = _fullness.value;
        final radius = BorderRadius.vertical(top: Radius.circular(widget.cornerRadius * (1 - t)));
        final column = Padding(
          padding: EdgeInsets.only(top: safeTop * t),
          child: Column(
            mainAxisSize: expandable ? MainAxisSize.max : MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (widget.handle != null)
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (_) => _dragStart(),
                  onVerticalDragUpdate: (d) => _dragUpdate(d.delta.dy),
                  onVerticalDragEnd: (d) => _dragEnd(d.primaryVelocity ?? 0),
                  onVerticalDragCancel: () => _dragEnd(0),
                  child: widget.handle,
                ),
              // The same widget in both modes, so the body keeps its state
              // when a sheet turns out tall.
              Flexible(fit: expandable ? FlexFit.tight : FlexFit.loose, child: body),
            ],
          ),
        );
        return widget.surface(context, radius, column);
      },
    );
    Widget sheet = AdaptiveSheetMetrics(
      fullness: _fullness,
      expandable: _expandable,
      child: _SheetBox(
        key: _boxKey,
        pos: _pos,
        forceExpandable: widget.alwaysExpandable,
        keyboard: keyboard,
        onExpandable: () => _expandable.value = true,
        child: content,
      ),
    );
    if (widget.dragFromContent) {
      sheet = NotificationListener<ScrollNotification>(
        onNotification: _onScroll,
        child: GestureDetector(
          // Anything in the sheet that does not scroll drags it (a scrolling
          // child wins the gesture, as in Material's own sheet).
          onVerticalDragStart: (_) => _dragStart(),
          onVerticalDragUpdate: (d) => _dragUpdate(d.delta.dy),
          onVerticalDragEnd: (d) => _dragEnd(d.primaryVelocity ?? 0),
          onVerticalDragCancel: () => _dragEnd(0),
          child: sheet,
        ),
      );
    }
    return sheet;
  }
}

/// Sizes the sheet: a short child hugs its height; a child taller than
/// [kSheetDetent] of the screen is given exactly the height the drag has
/// reached. Below the detent the sheet keeps that height and slides down.
class _SheetBox extends SingleChildRenderObjectWidget {
  const _SheetBox({
    super.key,
    required this.pos,
    required this.forceExpandable,
    required this.keyboard,
    required this.onExpandable,
    required super.child,
  });

  final ValueListenable<double> pos;
  final bool forceExpandable;

  /// How much of the child's height only clears the keyboard.
  final double keyboard;
  final VoidCallback onExpandable;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderSheetBox(pos: pos, expandable: forceExpandable, keyboard: keyboard, onExpandable: onExpandable);

  @override
  void updateRenderObject(BuildContext context, _RenderSheetBox renderObject) {
    renderObject
      ..pos = pos
      ..keyboard = keyboard
      ..onExpandable = onExpandable;
  }
}

class _RenderSheetBox extends RenderShiftedBox {
  _RenderSheetBox({
    required ValueListenable<double> pos,
    required this.expandable,
    required double keyboard,
    required this.onExpandable,
  }) : _pos = pos,
       _keyboard = keyboard,
       super(null);

  ValueListenable<double> _pos;
  bool expandable;

  /// The height of the sheet at rest, as of the last layout.
  double restHeight = 0;
  VoidCallback onExpandable;

  double _keyboard;
  set keyboard(double value) {
    if (_keyboard == value) return;
    _keyboard = value;
    markNeedsLayout();
  }

  set pos(ValueListenable<double> value) {
    if (_pos == value) return;
    if (attached) _pos.removeListener(markNeedsLayout);
    _pos = value;
    if (attached) _pos.addListener(markNeedsLayout);
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _pos.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _pos.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final c = constraints;
    final width = c.maxWidth;
    final maxH = c.maxHeight.isFinite ? c.maxHeight : 800.0;
    final pos = _pos.value.clamp(0.0, 1.0);
    double height = 0;
    var resolved = false;
    if (!expandable) {
      child.layout(BoxConstraints(minWidth: width, maxWidth: width, maxHeight: maxH), parentUsesSize: true);
      final natural = child.size.height;
      // Typing in a short sheet lifts it; that does not make it a tall one.
      if (natural - _keyboard > kSheetDetent * maxH + .5) {
        expandable = true;
        SchedulerBinding.instance.addPostFrameCallback((_) => onExpandable());
      } else {
        height = natural;
        resolved = true;
        (child.parentData! as BoxParentData).offset = Offset(0, (1 - pos) * height);
      }
    }
    if (!resolved) {
      final extent = math.max(pos, kSheetDetent);
      height = extent * maxH;
      // Two thirds of the screen less the keyboard would leave a strip.
      height = math.max(height, math.min(height + _keyboard, maxH * .92));
      child.layout(BoxConstraints.tightFor(width: width, height: height));
      (child.parentData! as BoxParentData).offset = Offset(0, math.max(0, kSheetDetent - pos) * maxH);
    }
    restHeight = height;
    size = c.constrain(Size(width, height));
  }

  @override
  double computeMinIntrinsicHeight(double width) => 0;
}

/// The grabber drawn at the top of a sheet. [color] defaults to the sheet
/// theme's handle colour.
class AdaptiveSheetHandle extends StatelessWidget {
  const AdaptiveSheetHandle({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final sheetTheme = theme.bottomSheetTheme;
    final size = sheetTheme.dragHandleSize ?? const Size(32, 4);
    final fill = color ?? sheetTheme.dragHandleColor ?? theme.colorScheme.onSurfaceVariant.withValues(alpha: .4);
    return SizedBox(
      height: kMinInteractiveDimension,
      width: double.infinity,
      child: Center(
        child: Semantics(
          label: MaterialLocalizations.of(context).modalBarrierDismissLabel,
          container: true,
          child: Container(
            width: size.width,
            height: size.height,
            decoration: ShapeDecoration(color: fill, shape: context.style.shape(size.height / 2)),
          ),
        ),
      ),
    );
  }
}

/// Opens [body] on an opaque [color] sheet (a remote screen's bezel) that
/// only its handle drags, so touches inside the body stay the body's.
Route<T> screenSheetRoute<T>(BuildContext context, Widget body, {RouteSettings? settings}) => adaptiveSheetRoute<T>(
  context,
  settings: settings,
  body: body,
  alwaysExpandable: true,
  dragFromContent: false,
  cornerRadius: 24,
  handle: const AdaptiveSheetHandle(),
  surface: (context, radius, content) => CornerClip(
    corners: radius,
    child: ColoredBox(color: screenBezel, child: content),
  ),
);

/// The frame around a screen of another machine, in every theme.
const screenBezel = Color(0xFF1B1F25);
