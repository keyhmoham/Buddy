import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../domain/models/chat_summary.dart';
import '../../domain/models/uploaded_file.dart';

/// The app's navigator, for what is raised outside any page: the
/// confirmations of the desktop host agent, a menu whose page has closed.
final appNavigatorKey = GlobalKey<NavigatorState>();

/// The way from one page of the app to another.
///
/// A feature never imports a feature above it (see `docs/architecture.md`);
/// it opens any page by its address (`AppPaths`) here. The answers are in
/// `app/router/`, the only place that knows every page.
abstract class AppRoutes {
  const AppRoutes();

  static AppRoutes? _installed;

  /// Set once at start, by the app and by the tests' set-up.
  static set current(AppRoutes routes) => _installed = routes;

  static AppRoutes get current => _installed ?? (throw StateError('AppRoutes.current is not set'));

  /// Opens the page at [path] over the one the person is on, and ends when it
  /// closes. [known] is what the page shows at once instead of reading it: the
  /// thing itself where the caller has it.
  Future<Object?> open(BuildContext context, String path, {Object? known});

  /// Goes to the place at [path]: whatever is open over the place the person
  /// was on closes.
  void go(BuildContext context, String path, {Object? known});

  /// Shows another part of the open page: its address changes, the page stays,
  /// and there is nothing more to go back through.
  void move(BuildContext context, String path, {Object? known});

  /// Says better where the person is: the place stays, whatever is open over it
  /// stays, and there is nothing more to go back through.
  void correct(BuildContext context, String path, {Object? known});

  /// A chat: beside the page, or as a page of its own.
  void openChat(BuildContext context, ChatSummary chat);

  /// A space the person is in: the one with this [id], else with this [name].
  Future<void> openSpace(BuildContext context, {String id = '', String name = ''});

  /// The account's menu, at [anchor].
  Future<void> openProfileMenu(BuildContext context, {BuildContext? anchor});

  /// A shared file (a video, a photo, a document), to play or read.
  Future<void> openSharedFile(
    BuildContext context, {
    required UploadedFile file,
    required String url,
    required Map<String, String> headers,
    Future<Uint8List> Function(UploadedFile file)? download,
  });
}
