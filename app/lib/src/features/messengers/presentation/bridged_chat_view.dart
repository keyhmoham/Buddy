import 'package:flutter/material.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../core/l10n/l10n.dart';
import 'agent_desk_page.dart' deferred as agent_desk;
import 'agent_reply.dart';
import 'bridged_chat_page.dart';
import 'bridged_room_page.dart';
import 'network_mark.dart';
import '../../../domain/models/chat_summary.dart';

/// Whether messenger chats use the same screen as Decillion direct chats.
bool useDecillionChatScreen = true;

/// The agents' desk, loaded the first time one is opened.
final _agentDesk = DeferredLoader(() => agent_desk.loadLibrary());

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
    // The Decillion chat screen is the default; the earlier page stays for one release as a way back.
    if (useDecillionChatScreen) {
      return BridgedRoomPage(
        dependencies: dependencies,
        repo: repo,
        api: api,
        chatId: chat.roomId,
        agents: dependencies.agentApi,
        platformName: networkName(chat.network),
        plugins: dependencies.messengerPlugins,
        richHost: AgentRichHost(service: dependencies.service),
        deskBuilder: (context, space, room, title) => _DeferredAgentDesk(dependencies: dependencies, spaceId: space, roomId: room, title: title),
        embedded: embedded,
      );
    }
    return BridgedChatPage(
      repo: repo,
      api: api,
      chatId: chat.roomId,
      agents: dependencies.agentApi,
      platformName: networkName(chat.network),
      plugins: dependencies.messengerPlugins,
      richHost: AgentRichHost(service: dependencies.service),
      deskBuilder: (context, space, room, title) => _DeferredAgentDesk(dependencies: dependencies, spaceId: space, roomId: room, title: title),
      embedded: embedded,
    );
  }
}


class _DeferredAgentDesk extends StatefulWidget {
  const _DeferredAgentDesk({required this.dependencies, required this.spaceId, required this.roomId, required this.title});
  final AppDependencies dependencies;
  final String spaceId;
  final String roomId;
  final String title;

  @override
  State<_DeferredAgentDesk> createState() => _DeferredAgentDeskState();
}

class _DeferredAgentDeskState extends State<_DeferredAgentDesk> {
  bool _ready = _agentDesk.isLoaded;

  @override
  void initState() {
    super.initState();
    if (!_ready) {
      _agentDesk.ensure()?.then((_) {
        if (mounted) setState(() => _ready = true);
      }).ignore();
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_ready) return const Center(child: SizedBox(width: 28, height: 28, child: CircularProgressIndicator(strokeWidth: 2)));
    return agent_desk.AgentDesk(dependencies: widget.dependencies, spaceId: widget.spaceId, roomId: widget.roomId, title: widget.title);
  }
}
