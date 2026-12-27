import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../domain/models/chat_summary.dart';
import 'agent_reply.dart';
import 'bridged_room_page.dart';
import 'network_mark.dart';

/// A bridged chat's page, for a row of the Chats list. [embedded] puts it in the
/// detail pane beside the list (no back button of its own).
class BridgedChatView extends StatelessWidget {
  const BridgedChatView({super.key, required this.chat, this.embedded = false});
  final ChatSummary chat;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final repo = context.read(messengersProvider);
    final api = context.read(messengerApiProvider);
    if (repo == null || api == null) {
      return Scaffold(body: Center(child: Text(context.l10n.messengersAreNotAvailableOnThis)));
    }
    return BridgedRoomPage(
      repo: repo,
      api: api,
      chatId: chat.roomId,
      agents: context.read(agentApiProvider),
      platformName: networkName(chat.network),
      plugins: context.read(messengerPluginsProvider),
      richHost: AgentRichHost(service: context.read(buddyServiceProvider)),
      embedded: embedded,
    );
  }
}
