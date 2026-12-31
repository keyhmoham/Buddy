import 'package:flutter/material.dart';

import '../../../core/utils/deferred_loader.dart';
import '../../../domain/models/post.dart';
import '../../../shared/navigation/deferred_destination.dart';
import 'workspace_screen.dart' deferred as workspace;

/// The way into the workspace library: the workspace desk, its tools and
/// Elpian stack stay off the initial bundle until someone opens a space, a
/// search, a post or a profile. Every page goes through one loader, so after
/// the first the library opens at once.
final _workspace = DeferredLoader(() => workspace.loadLibrary());

/// Loads the workspace library (instant once loaded).
Future<void> loadWorkspace() async => _workspace.ensure();

/// The search over Tooti, or over the space [spaceId].
Widget searchPage({
  String query = '',
  String spaceId = '',
  String name = '',
  String tab = '',
  void Function(String query, String tab)? onAsked,
}) => DeferredDestination(
  loader: _workspace,
  builder: (_) => workspace.SearchPage(query: query, spaceId: spaceId, name: name, tab: tab, onAsked: onAsked),
);

/// The profile of a person, an agent, an app, a space or a room; [section]
/// says which (see `entityProfile`).
Widget profilePage({required String section, String id = '', String title = '', String spaceId = ''}) =>
    DeferredDestination(
      loader: _workspace,
      builder: (_) => workspace.entityProfile(section: section, id: id, title: title, spaceId: spaceId),
    );

/// The post [id], which is [known] where it was just on the screen.
Widget postPage(String id, {SocialPost? known}) => DeferredDestination(
  loader: _workspace,
  builder: (_) => workspace.PostPage(id: id, known: known),
);

/// The space [spaceId] with its room [roomId] open, "" for its feed, on the
/// thread [threadId] of it, "" for the main one.
Widget spacePage({
  Key? key,
  required String spaceId,
  String name = '',
  String roomId = '',
  String threadId = '',
  void Function(String room, String thread, {required bool corrected})? onPlace,
  VoidCallback? onLeave,
  bool desktopShell = false,
}) => DeferredDestination(
  key: key,
  loader: _workspace,
  builder: (_) => workspace.WorkspaceScreen(
    spaceId: spaceId,
    name: name,
    roomId: roomId,
    threadId: threadId,
    onPlace: onPlace,
    onLeave: onLeave,
    desktopShell: desktopShell,
  ),
);
