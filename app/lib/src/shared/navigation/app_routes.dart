import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../domain/models/uploaded_file.dart';
import '../app_dependencies.dart';
import '../../domain/models/chat_summary.dart';

/// The app's navigator, for what is raised outside any page: the
/// confirmations of the desktop host agent, a menu whose page has closed.
final appNavigatorKey = GlobalKey<NavigatorState>();

/// The pages one area of the app opens in another.
///
/// A feature never imports a feature above it (see `docs/architecture.md`);
/// when it has to open one, it asks here. The answers are in `app/router.dart`,
/// the only place that knows every page.
abstract class AppRoutes {
  const AppRoutes();

  static AppRoutes? _installed;

  /// Set once at start, by the app and by the tests' set-up.
  static set current(AppRoutes routes) => _installed = routes;

  static AppRoutes get current =>
      _installed ?? (throw StateError('AppRoutes.current is not set'));

  /// A chat: beside the page, in a panel or as a page of its own.
  Future<void> openChat(
    BuildContext context,
    AppDependencies dependencies,
    ChatSummary chat,
  );

  /// The profile of a person.
  Future<void> openAccountProfile(
    BuildContext context,
    AppDependencies dependencies, {
    required String accountId,
    String handle = '',
  });

  /// The profile of something found by name in [section] (Agents, Apps…).
  Future<void> openEntityProfile(
    BuildContext context,
    AppDependencies dependencies, {
    required String section,
    required String title,
    String id = '',
  });

  /// Where messengers are connected and set up.
  Future<void> openMessengerSettings(
    BuildContext context,
    AppDependencies dependencies,
  );

  /// The account's menu, at [anchor].
  Future<void> openProfileMenu(
    BuildContext context,
    AppDependencies dependencies, {
    BuildContext? anchor,
  });

  /// A shared file (a video, a photo, a document), to play or read.
  Future<void> openSharedFile(
    BuildContext context, {
    required UploadedFile file,
    required String url,
    required Map<String, String> headers,
    Future<Uint8List> Function(UploadedFile file)? download,
  });
}

/// A page with a pane for the chat a person opens on it: a direct or
/// messenger chat goes to that pane instead of over the page.
class ChatBeside extends InheritedWidget {
  const ChatBeside({super.key, required this.show, required super.child});

  final ValueChanged<ChatSummary> show;

  @override
  bool updateShouldNotify(ChatBeside oldWidget) => false;
}
