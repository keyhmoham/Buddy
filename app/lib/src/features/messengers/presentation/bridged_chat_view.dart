import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../shared/app_dependencies.dart';
import 'agent_reply.dart';
import 'bridged_room_page.dart';
import 'network_mark.dart';

/// A bridged chat's page, for a row of the Chats list. [embedded] puts it in the
/// detail pane beside the list (no back button of its own).
class BridgedChatView extends StatelessWidget {
  const BridgedChatView({super.key, required this.dependencies, required this.chat, this.embedded = false});
  final AppDependencies dependencies;
  final ChatSummary chat;
  final bool embedded;

  @override
  Widget build(BuildContext context) {
    final repo = dependencies.messengers;
    final api = dependencies.messengerApi;
    if (repo == null || api == null) {
      return Scaffold(body: Center(child: Text(context.l10n.messengersAreNotAvailableOnThis)));
    }
    return BridgedRoomPage(
      dependencies: dependencies,
      repo: repo,
      api: api,
      chatId: chat.roomId,
      agents: dependencies.agentApi,
      platformName: networkName(chat.network),
      plugins: dependencies.messengerPlugins,
      richHost: AgentRichHost(service: dependencies.service),
      embedded: embedded,
    );
  }
}
