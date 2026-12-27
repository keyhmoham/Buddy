import 'package:flutter/material.dart';

import '../../../core/utils/deferred_loader.dart';
import '../../../domain/models/post.dart';
import '../../../shared/navigation/deferred_destination.dart';
import 'workspace_screen.dart' deferred as workspace;

/// The way into the workspace library from the feed and the shell: the
/// workspace desk, its tools and Elpian stack stay off the initial bundle
/// until someone opens a space, Explore or a profile. Every entry goes
/// through one loader, so after the first the library opens at once.
final _workspace = DeferredLoader(() => workspace.loadLibrary());

/// Loads the workspace library (instant once loaded).
Future<void> loadWorkspace() async => _workspace.ensure();

/// Explore from the feed: a search across Buddy with no space scope.
Future<void> showExplore(
  BuildContext context, {
  String query = '',
  ValueChanged<String>? onOpenSpace,
}) async {
  await _workspace.ensure();
  if (!context.mounted) return;
  return workspace.showExplore(
    context,
    query: query,
    onOpenSpace: onOpenSpace,
  );
}

/// Opens a profile (person, agent, app, space) found by an inline search.
Future<void> showExploreEntity(
  BuildContext context, {
  required String section,
  required String title,
  String id = '',
}) async {
  await _workspace.ensure();
  if (!context.mounted) return;
  return workspace.showExploreEntity(
    context,
    section: section,
    title: title,
    id: id,
  );
}

/// Opens a post found by an inline search.
Future<void> showExplorePost(
  BuildContext context,
  SocialPost post,
) async {
  await _workspace.ensure();
  if (!context.mounted) return;
  return workspace.showExplorePost(context, post);
}

/// A person's profile, wherever a post names them.
Future<void> showAccountProfile(
  BuildContext context, {
  required String accountId,
  String handle = '',
}) async {
  await _workspace.ensure();
  if (!context.mounted) return;
  await workspace.showAccountProfile(
    context,
    accountId: accountId,
    handle: handle,
  );
}

/// The workspace desk for [initialWorkspace]. Call [loadWorkspace] first.
Widget workspaceScreen({
  Key? key,
  required String initialWorkspace,
  String? initialSpaceId,
  String? initialRoom,
  String? initialRoomId,
  VoidCallback? onBackToFeed,
  ValueChanged<String>? onWorkspaceChanged,
  bool desktopShell = false,
}) => workspace.WorkspaceScreen(
  key: key,
  initialWorkspace: initialWorkspace,
  initialSpaceId: initialSpaceId,
  initialRoom: initialRoom,
  initialRoomId: initialRoomId,
  onBackToFeed: onBackToFeed,
  onWorkspaceChanged: onWorkspaceChanged,
  desktopShell: desktopShell,
);

/// The workspace, shown once its library has loaded.
Widget deferredWorkspaceScreen({
  Key? key,
  required String initialWorkspace,
  String? initialSpaceId,
  String? initialRoom,
  String? initialRoomId,
  VoidCallback? onBackToFeed,
  ValueChanged<String>? onWorkspaceChanged,
  bool desktopShell = false,
}) => DeferredDestination(
  key: key,
  loader: _workspace,
  builder: (_) => workspaceScreen(
    initialWorkspace: initialWorkspace,
    initialSpaceId: initialSpaceId,
    initialRoom: initialRoom,
    initialRoomId: initialRoomId,
    onBackToFeed: onBackToFeed,
    onWorkspaceChanged: onWorkspaceChanged,
    desktopShell: desktopShell,
  ),
);
