import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../domain/models/chat_summary.dart';
import '../domain/models/uploaded_file.dart';
import '../features/chats/presentation/chat_page.dart' as chats;
import '../features/conversation/presentation/widgets/shared_file_viewer.dart' as files;
import '../features/music/presentation/music_library_page.dart' as music;
import '../features/settings/presentation/profile_menu.dart' as settings;
import '../features/workspace/presentation/workspace_entry.dart' as workspace;
import '../shared/navigation/app_routes.dart';

/// Every page that one feature opens in another (see [AppRoutes]).
class AppRouter extends AppRoutes {
  const AppRouter();

  @override
  Future<void> openChat(BuildContext context, ChatSummary chat) => chats.showChat(context, chat);

  @override
  Future<void> openMusicLibrary(BuildContext context) => music.openMusicLibrary(context);

  @override
  Future<void> openAccountProfile(BuildContext context, {required String accountId, String handle = ''}) =>
      workspace.showAccountProfile(context, accountId: accountId, handle: handle);

  @override
  Future<void> openEntityProfile(
    BuildContext context, {
    required String section,
    required String title,
    String id = '',
  }) => workspace.showExploreEntity(context, section: section, title: title, id: id);

  @override
  Future<void> openMessengerSettings(BuildContext context) => settings.openMessengerSettings(context);

  @override
  Future<void> openProfileMenu(BuildContext context, {BuildContext? anchor}) =>
      settings.showProfileMenu(context, anchor: anchor);

  @override
  Future<void> openSharedFile(
    BuildContext context, {
    required UploadedFile file,
    required String url,
    required Map<String, String> headers,
    Future<Uint8List> Function(UploadedFile file)? download,
  }) => files.openSharedFile(context, file: file, url: url, headers: headers, download: download);
}
