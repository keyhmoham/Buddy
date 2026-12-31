import 'dart:async';

import 'package:flutter/material.dart';

import '../../../design/layout/breakpoints.dart';
import '../../../design/widgets/adaptive_sheet.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../desk/presentation/desk_controller.dart';
import 'computer_session.dart';

/// Below this width the computer opens in a bottom sheet, else as a card
/// window on the desk (the workspace's own breakpoint).
const double computerSheetBreakpoint = Breakpoints.expanded;

/// Opens the project's computer, its desktop live and driven: a card window
/// on the desk on wide screens, a bottom sheet on phones.
Future<void> openComputer(BuildContext context, String spaceId) async {
  final desk = DeskScope.maybeOf(context);
  if (desk != null && MediaQuery.sizeOf(context).width >= computerSheetBreakpoint) {
    await desk.openComputer();
    return;
  }
  if (context.mounted) await AppRoutes.current.open(context, AppPaths.computer(spaceId));
}

/// The computer as a page: a sheet on phones, a docked panel on wide screens
/// that have no desk to host it, and with [fullScreen] the whole window.
class ComputerPanel extends StatelessWidget {
  const ComputerPanel({super.key, required this.spaceId, required this.onClose, this.fullScreen = false});
  final String spaceId;
  final VoidCallback onClose;
  final bool fullScreen;

  @override
  Widget build(BuildContext context) {
    final session = ComputerSession(spaceId: spaceId, fullScreen: fullScreen, onClose: onClose);
    return fullScreen
        ? Scaffold(
            backgroundColor: screenBezel,
            body: SafeArea(child: session),
          )
        : ColoredBox(color: screenBezel, child: session);
  }
}
