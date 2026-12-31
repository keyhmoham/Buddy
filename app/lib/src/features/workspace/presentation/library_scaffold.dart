import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../design/widgets/glass_surface.dart';
import '../../../shared/navigation/chat_parts.dart';

/// The page of a chat whose library is a drawer. Where [library] is null the
/// page shows it itself, or has none.
class LibraryScaffold extends StatefulWidget {
  const LibraryScaffold({super.key, required this.parts, this.library, this.backgroundColor, required this.body});

  /// Says whether the drawer is open, and hears when it was dragged or closed.
  final ChatParts parts;
  final WidgetBuilder? library;
  final Color? backgroundColor;
  final Widget body;

  @override
  State<LibraryScaffold> createState() => _LibraryScaffoldState();
}

class _LibraryScaffoldState extends State<LibraryScaffold> {
  final _scaffold = GlobalKey<ScaffoldState>();

  @override
  void initState() {
    super.initState();
    widget.parts.addListener(_later);
    _later();
  }

  @override
  void didUpdateWidget(LibraryScaffold old) {
    super.didUpdateWidget(old);
    // A window that became narrow has the drawer from now on.
    if ((widget.library == null) != (old.library == null)) _later();
  }

  @override
  void dispose() {
    widget.parts.removeListener(_later);
    super.dispose();
  }

  /// After the frame, once the drawer is there; and the page may be told while
  /// it is being built.
  void _later() => WidgetsBinding.instance
    ..addPostFrameCallback((_) => _sync())
    ..ensureVisualUpdate();

  void _sync() {
    final scaffold = _scaffold.currentState, open = widget.parts.libraryOpen;
    if (scaffold == null || !scaffold.hasDrawer || scaffold.isDrawerOpen == open) return;
    open ? scaffold.openDrawer() : scaffold.closeDrawer();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    key: _scaffold,
    backgroundColor: widget.backgroundColor,
    onDrawerChanged: (open) => widget.parts.openLibrary(open: open),
    drawer: widget.library == null
        ? null
        : Drawer(
            backgroundColor: Colors.transparent,
            width: math.min(340, MediaQuery.sizeOf(context).width * .88),
            child: GlassDrawerSurface(child: Builder(builder: widget.library!)),
          ),
    body: widget.body,
  );
}
