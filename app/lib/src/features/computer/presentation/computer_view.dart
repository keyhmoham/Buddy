import 'dart:async';

import 'package:flutter/material.dart';

import '../../../data/services/buddy_service.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/widgets/adaptive_sheet.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../desk/presentation/desk_controller.dart';
import 'computer_session.dart';

/// Below this width the computer opens in a bottom sheet, else as a card
/// window on the desk (the workspace's own breakpoint).
const double computerSheetBreakpoint = Breakpoints.expanded;

/// Opens the project's computer, its desktop live and driven: a card window
/// on the desk on wide screens, a bottom sheet on phones.
Future<void> openComputer(
  BuildContext context,
  BuddyService service,
  String spaceId,
) async {
  final desk = DeskScope.maybeOf(context);
  if (desk != null &&
      MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    await desk.openComputer();
    return;
  }
  await showComputerSheet(context, service: service, spaceId: spaceId);
}

/// The computer in a bottom sheet on phones, or a docked panel on wide
/// screens that have no desk to host it. Its body is a remote screen, so the
/// sheet is not dragged by it: the handle and the close button dismiss it.
Future<void> showComputerSheet(
  BuildContext context, {
  required BuddyService service,
  required String spaceId,
}) {
  if (MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    return showFloatingPanel(
      context,
      Builder(
        builder: (panel) => ColoredBox(
          color: const Color(0xFF1B1F25),
          child: ComputerSession(
            service: service,
            spaceId: spaceId,
            onClose: () => Navigator.of(panel).pop(),
          ),
        ),
      ),
      maxWidth: 960,
    );
  }
  return showOpaqueAdaptiveSheet<void>(
    context,
    // Opaque bezel, not the frosted app-sheet chrome. The screen is touched,
    // so only the handle moves the sheet.
    color: const Color(0xFF1B1F25),
    body: Builder(
      builder: (sheet) => ComputerSession(
        service: service,
        spaceId: spaceId,
        onClose: () => Navigator.of(sheet).pop(),
      ),
    ),
  );
}

