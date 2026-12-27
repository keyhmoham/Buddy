part of '../bridged_room_page.dart';

/// The person's own agents beside the chat.
mixin _BridgedRoomPageAgents on _BridgedRoomPageBase {
  /// The chat's agent thread and twin room, once the chat is known (it may not be in the list yet when the page opens).
  void _makeAgent() {
    final chat = _chat;
    final agents = widget.agents;
    // A chat that is only looked at gets no twin room and no agents until it is joined.
    if (_agent != null || agents == null || chat == null || _join != null) return;
    _agent = AgentChatController(agents, ref.read(liveProvider), platform: chat.platform, chatId: chat.id)
      ..addListener(_agentChanged);
    unawaited(_agent!.load());
  }

  /// The twin room became known: the agents that can be mentioned are the ones in it.
  void _agentChanged() {
    if (!mounted) return;
    setState(() {});
  }

  void _prefetch(List<BridgedMessage> msgs, BridgedChat chat) {
    final host = widget.plugins;
    if (host == null || _prefetching) return;
    final todo = [
      for (final m in msgs.reversed)
        if (!host.known(m, chat)) m,
    ].take(60).toList();
    if (todo.isEmpty) return;
    _prefetching = true;
    unawaited(
      host.prefetch(todo, chat).catchError((Object _) {}).whenComplete(() {
        _prefetching = false;
        if (mounted) setState(() {});
      }),
    );
  }

  Future<void> _loadEntries() async {
    final chat = _chat;
    final host = widget.plugins;
    if (chat == null || host == null) return;
    try {
      final all = await host.composerEntries(chat);
      // The sheet has its own Poll tile wherever the chat takes polls, and the generic plugin offers
      // the same dialog: one tile for it, not two.
      final keep = [
        for (final e in all)
          if (!(chat.caps.poll && e.action is PluginDialog && (e.action as PluginDialog).kind == 'poll')) e,
      ];
      if (mounted) setState(() => _entries = keep);
    } catch (_) {
      // The menu just has no extras.
    }
  }

  Future<void> _ask() async {
    final chat = _chat;
    final agent = _agent;
    if (chat == null || agent == null) return;
    if (!mounted) return;
    final choice = await showAskAgentSheet(context, platformName: _platformName, agents: agent.choices);
    if (choice == null) return;
    final messages = widget.repo.messagesOf(chat.id);
    final shown = agentContextFor(chat, _platformName, messages);
    final n = (shown['messages'] as List).length;
    await agent.ask(
      choice.instruction,
      shown,
      agent: choice.agent,
      computer: choice.computer,
      about: appL10n.theLatestMessages(n),
    );
    if (agent.error != null && mounted) say(agent.error!);
  }

  Future<void> _followUp(AgentExchange from, String text) async {
    final chat = _chat;
    final agent = _agent;
    if (chat == null || agent == null || text.trim().isEmpty) return;
    final shown = agentContextFor(chat, _platformName, widget.repo.messagesOf(chat.id));
    await agent.ask(text.trim(), shown, agent: from.agentId, computer: from.computer, about: context.l10n.yourAnswer2);
    if (agent.error != null && mounted) say(agent.error!);
  }
}
