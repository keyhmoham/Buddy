import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../../shared/navigation/app_routes.dart';
import '../../../shared/widgets/workspace_header.dart';

/// The bar over the home of a theme that draws one of its own.
class HomeBar extends ConsumerWidget {
  const HomeBar({super.key, this.compact = false, this.anchored = false});

  /// As a phone has it.
  final bool compact;

  /// At the top of the page, and not floating over it.
  final bool anchored;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final session = ref.watch(sessionProvider);
    return WorkspaceHeader(
      compact: compact,
      anchored: anchored,
      feed: true,
      onOpenNotifications: () => unawaited(AppRoutes.current.open(context, AppPaths.notifications())),
      handle: session.session?.handle ?? '',
      accountId: session.accountId,
      avatar: ref.read(tootiServiceProvider).avatarImage(session.avatar),
      // The profile and the administration are in the settings; the pinned
      // windows are not.
      onOpenWidgetsLibrary: () => unawaited(AppRoutes.current.open(context, AppPaths.widgets())),
    );
  }
}
