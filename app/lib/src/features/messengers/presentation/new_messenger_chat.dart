import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/messengers.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_login.dart';
import 'bridged_summary.dart';

/// Starts (or finds) the chat with [pick] on its network and gives it as a row of the Chats list.
Future<ChatSummary?> startNetworkChat(BuildContext context, NewChatPick pick) async {
  final repo = context.read(messengersProvider);
  final api = context.read(messengerApiProvider);
  if (repo == null || api == null) return null;
  try {
    final id = await api.startDm(pick.platform.id, pick.login, pick.who);
    await repo.refreshChats();
    final chat = repo.chat(id);
    if (chat == null) {
      if (context.mounted) {
        context.showMessage(context.l10n.theChatWasMadeItWill);
      }
      return null;
    }
    return summaryOfBridged(chat, imageUrl: api.mediaUrl(chat.avatar) ?? '');
  } on GatewayException catch (e) {
    if (context.mounted) context.showMessage(e.message);
    return null;
  }
}

/// Who to write to, on which network and from which of the person's accounts there.
class NewChatPick {
  const NewChatPick(this.platform, this.login, this.who);
  final MessengerPlatform platform;
  final String login;
  final String who;
}
