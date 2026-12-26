import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/utils/deferred_loader.dart';
import '../../../shared/app_dependencies.dart';
import '../../desk/presentation/desk_controller.dart';
import 'dm_desk_panel.dart' deferred as dm_desk;

final _dmDesk = DeferredLoader(() => dm_desk.loadLibrary());

/// Loads the desk of a direct chat.
Future<void> loadDeskPanel() async => _dmDesk.ensure();

/// Loads the DM desk (tools / Elpian / computer) only when the Desk tab is
/// painted — keeps that stack out of the Pulse/chats entry chunk.
class DeferredDmDeskPanel extends StatefulWidget {
  const DeferredDmDeskPanel({
    required this.dependencies,
    required this.controller,
    required this.spaceId,
    required this.roomId,
    required this.title,
    this.topInset = 0,
    this.bottomInset = 0,
    this.board = false,
    this.trailing,
  });

  final AppDependencies dependencies;
  final DeskController controller;
  final String spaceId;
  final String roomId;
  final String title;
  final double topInset;
  final double bottomInset;
  final bool board;
  final Widget? trailing;

  @override
  State<DeferredDmDeskPanel> createState() => DeferredDmDeskPanelState();
}

class DeferredDmDeskPanelState extends State<DeferredDmDeskPanel> {
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _ready = _dmDesk.isLoaded;
    if (!_ready) {
      _dmDesk.ensure()?.then((_) {
        if (mounted) setState(() => _ready = true);
      }).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) {
      return const Center(
        child: SizedBox(
          width: 28,
          height: 28,
          child: CircularProgressIndicator(strokeWidth: 2),
        ),
      );
    }
    return dm_desk.DmDeskPanel(
      dependencies: widget.dependencies,
      controller: widget.controller,
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      title: widget.title,
      topInset: widget.topInset,
      bottomInset: widget.bottomInset,
      board: widget.board,
      trailing: widget.trailing,
    );
  }
}
