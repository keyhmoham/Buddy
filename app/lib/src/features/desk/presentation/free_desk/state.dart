part of '../free_desk.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _FreeDeskBase extends State<FreeDesk>
    with SingleTickerProviderStateMixin {
  // The view.
  late Offset _pan = Offset(0, widget.topInset);

  double _scale = 1;

  Size _viewport = Size.zero;

  late final AnimationController _glide;

  Tween<Offset>? _panTween;

  Tween<double>? _scaleTween;

  // Tools and selection.
  BoardTool _tool = BoardTool.select;

  String _shape = 'rect';

  String? _color;

  final Set<String> _selected = {};

  String? _editing;

  // Things being dragged or resized, ahead of the node.
  final Map<String, DeskItem> _live = {};

  final Map<String, Rect> _liveWindows = {};

  // The pointer gesture on the canvas itself.
  _Mode _mode = _Mode.none;

  Offset _anchor = Offset.zero;

  Offset _cursorAt = Offset.zero;

  double _startScale = 1;

  Offset _focalWorld = Offset.zero;

  List<Offset> _pen = [];

  DeskEnd? _arrowFrom;

  Rect? _snap;

  Map<String, DeskItem> _moveBase = {};

  Offset _moveDelta = Offset.zero;

  // A handle being dragged.
  Rect _resizeBase = Rect.zero;

  Offset _resizeAcc = Offset.zero;

  Offset _endBase = Offset.zero;

  /// Where the last pointer went down: a drawing starts there, not where
  /// the drag slop ended.
  Offset _downAt = Offset.zero;

  DateTime _lastTapAt = DateTime.fromMillisecondsSinceEpoch(0);

  Offset _lastTapPos = Offset.zero;

  // What this screen has seen, to point out what others add out of sight.
  Set<String> _known = {};

  final Set<String> _madeHere = {};

  bool _settled = false;

  bool _offscreenNew = false;

  final FocusNode _keys = FocusNode(debugLabel: 'free desk');

  DeskController get c;
  Offset _toWorld(Offset screen);
  Offset _toScreen(Offset world);
  Rect _toScreenRect(Rect r);
  bool get _narrow;
  double get _bottomBand;
  Rect _visibleWorld();
  void _glideTo(Offset pan, double scale);
  void _zoomAt(double factor, Offset about);
  void _zoomBy(double factor);
  void _fit();
  void _reveal(Rect r);
  List<DeskItem> get _items;
  Rect _windowRect(DeskWindow w);
  Rect? _boundsOf(DeskItem i);
  ArrowShape? _arrowOf(DeskItem a);
  ({String ref, Rect rect})? _boxAt(Offset p);
  DeskItem? _lineAt(Offset p);
  String _colorFor(String kind);
  void _setTool(BoardTool t);
  void _makeNote(Offset p);
  void _makeText(Offset p);
  void _makeShape(Rect r);
  void _makeArrow(DeskEnd from, DeskEnd to);
  void _makeStroke(List<Offset> points);
  Future<void> _editLabel(DeskItem arrow);
}
