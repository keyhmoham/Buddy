import 'package:flutter/material.dart';

import '../../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../shared/profile/profile_page.dart';
import 'group_profile.dart';
import 'person_profile.dart';

/// Opens the profile of a chat (a person, group or channel), or of one participant [userId] seen in it.
/// [onMessage] opens the direct chat that "Message" made; without it the page just closes after making it.
/// What the page returns is [leftGroup] when the person left the group, so the chat under it closes too.
Future<String?> openChatProfile(
  BuildContext context, {
  required MessengerRepository repo,
  required MessengerApi api,
  required String chatId,
  String userId = '',
  OpenDirect? onMessage,
}) {
  final chat = repo.chat(chatId);
  if (chat == null || isLocalChat(chatId)) return Future.value();
  return openProfile<String>(
    context,
    (_) => userId.isEmpty && chat.kind != 'dm'
        ? GroupProfilePage(repo: repo, api: api, chatId: chatId, onMessage: onMessage)
        : PersonProfilePage(repo: repo, api: api, chatId: chatId, userId: userId, onMessage: onMessage),
  );
}
