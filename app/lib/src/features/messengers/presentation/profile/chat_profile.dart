import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../shared/navigation/app_paths.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../chat_panel.dart';
import 'group_profile.dart';
import 'person_profile.dart';

/// Opens the profile of [chat] (a person, group or channel), or of one
/// participant [userId] seen in it.
void openChatProfile(BuildContext context, BridgedChat chat, {String userId = ''}) {
  // A chat this device keeps by itself has none.
  if (isLocalChat(chat.id)) return;
  final path = userId.isEmpty
      ? AppPaths.chatProfile(chat.platform, chat.id)
      : AppPaths.chatPerson(chat.platform, chat.id, userId);
  unawaited(AppRoutes.current.open(context, path));
}

/// The profile of [chat], or of the participant [userId].
Widget chatProfilePage(MessengerRepository repo, MessengerApi api, BridgedChat chat, {String userId = ''}) =>
    switch (chat) {
      _ when isLocalChat(chat.id) => Builder(builder: (context) => ChatWait(error: notYourChat(context))),
      BridgedChat(kind: != 'dm') when userId.isEmpty => GroupProfilePage(repo: repo, api: api, chatId: chat.id),
      _ => PersonProfilePage(repo: repo, api: api, chatId: chat.id, userId: userId),
    };
