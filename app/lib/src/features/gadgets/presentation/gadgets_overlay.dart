import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'gadget.dart';
import 'gadgets.dart';
import 'gadgets_edge_handle.dart';

/// App-wide host for account-scoped App UI gadgets as universal floating
/// gadgets. Mounted above the shell navigator (see [BuddyApp]) so gadgets
/// and the [GadgetsEdgeHandle] persist across every home tab (Chats /
/// Explore / You) and every pushed workspace route — one shared layer, not
/// per-tab.
class GadgetsOverlay extends ConsumerStatefulWidget {
  const GadgetsOverlay({
    super.key,
    required this.navigatorKey,
    required this.child,
  });

  /// The app navigator — the overlay wraps it, so sheets and gadget pages
  /// use this key rather than an ancestor lookup.
  final GlobalKey<NavigatorState> navigatorKey;
  final Widget child;

  @override
  ConsumerState<GadgetsOverlay> createState() => _GadgetsOverlayState();
}

class _GadgetsOverlayState extends ConsumerState<GadgetsOverlay> {
  /// The layer's one entry: the navigator, the gadgets and the edge handle.
  /// This layer sits above the navigator (MaterialApp.builder), so it brings
  /// its own [Overlay]: tooltips, menus and other floating widgets of the
  /// gadgets and the handle need one above them.
  late final OverlayEntry _layer = OverlayEntry(builder: _buildLayer);

  @override
  void didUpdateWidget(covariant GadgetsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    // The entry builds from [widget]: a new navigator child rebuilds it.
    _layer.markNeedsBuild();
  }

  @override
  Widget build(BuildContext context) => Overlay(initialEntries: [_layer]);

  Widget _buildLayer(BuildContext context) {
    return Consumer(
      builder: (context, ref, _) {
        final gadgets = ref.watch(gadgetsProvider);
        final universal = gadgets.universal;
        return Stack(
          fit: StackFit.expand,
          children: [
            widget.child,
            if (universal.isNotEmpty)
              Positioned.fill(
                child: _PassThrough(
                  child: GadgetLayer(gadgets: universal),
                ),
              ),
            // The edge tab is there only where there is a gadget to show or use: one of the account's own, or one of the
            // space (room, chat) on screen. With none, nothing is offered.
            if (gadgets.manageable.isNotEmpty)
              GadgetsEdgeHandle(
                navigatorKey: widget.navigatorKey,
                // Navigator is a child of this overlay (MaterialApp.builder),
                // so dialogs and gadget pages use its key context.
                hostContext: widget.navigatorKey.currentContext ?? context,
              ),
          ],
        );
      },
    );
  }
}

/// Hit-tests only opaque descendants; empty regions pass through to the shell.
class _PassThrough extends SingleChildRenderObjectWidget {
  const _PassThrough({required Widget child}) : super(child: child);

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderPassThrough();
}

class _RenderPassThrough extends RenderProxyBox {
  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) {
    // Only claim hits that land on a descendant that accepts them.
    return hitTestChildren(result, position: position);
  }
}

/// Mounts every space floater of [spaceId] on one shared Stack layer that
/// covers the whole workspace (left panel, chat and desk) — or a full-page
/// chat outside the workspace shell. Placement no longer confines the host.
class WorkspaceGadgets extends ConsumerStatefulWidget {
  const WorkspaceGadgets({
    super.key,
    this.spaceId = '',
    this.roomId = '',
    this.compact = false,
  });
  final String spaceId;
  final String roomId;
  final bool compact;

  @override
  ConsumerState<WorkspaceGadgets> createState() => _WorkspaceGadgetsState();
}

class _WorkspaceGadgetsState extends ConsumerState<WorkspaceGadgets> {
  GadgetsLease? _lease;

  @override
  void initState() {
    super.initState();
    _claim();
  }

  @override
  void didUpdateWidget(covariant WorkspaceGadgets oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.spaceId != widget.spaceId) {
      _releaseLater();
      _claim();
    }
  }

  @override
  void dispose() {
    _releaseLater();
    super.dispose();
  }

  /// Claims the gadgets for this space once the frame is built: a claim
  /// changes what is shown, which must not happen during a build.
  void _claim() {
    final spaceId = widget.spaceId;
    if (spaceId.isEmpty) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || widget.spaceId != spaceId) return;
      _lease = ref.read(gadgetsProvider.notifier).lease(spaceId);
    });
  }

  /// Gives the claim back after this frame, as the widgets that show gadgets
  /// may be going too.
  void _releaseLater() {
    final lease = _lease;
    _lease = null;
    if (lease != null) scheduleMicrotask(lease.release);
  }

  @override
  Widget build(BuildContext context) {
    final gadgets = ref.watch(gadgetsProvider);
    // Only the surface that has the claim shows its gadgets: under a direct
    // chat floating over a workspace, the workspace's step aside.
    if (widget.spaceId.isEmpty || gadgets.spaceId != widget.spaceId || gadgets.spaceFloaters.isEmpty) {
      return const SizedBox.shrink();
    }
    return _PassThrough(
      child: GadgetLayer(
        gadgets: gadgets.spaceFloaters,
        spaceId: widget.spaceId,
        roomId: widget.roomId,
        compact: widget.compact,
      ),
    );
  }
}
