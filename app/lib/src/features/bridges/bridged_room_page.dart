import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../app_dependencies.dart';
import '../../core/l10n/l10n.dart';
import '../../core/network/messenger_api.dart';
import '../../core/theme/app_spacing.dart';
import '../../data/models/bot.dart';
import '../../data/models/messenger.dart';
import '../../data/models/space.dart';
import '../../data/repositories/agent_overlay_repository.dart';
import '../../data/repositories/messenger_repository.dart';
import '../../shared/widgets/app_form.dart';
import '../../shared/widgets/floating_chat_header.dart';
import '../../shared/widgets/page_app_bar.dart';
import '../local_messenger/room_sync.dart' show isLocalChat;
import '../messenger/presentation/chat_page.dart' show ChatAvatar;
import '../rooms/presentation/widgets/room_chat.dart';
import 'agent_reply.dart';
import 'agent_widgets.dart';
import 'bridged_summary.dart';
import 'chat/attachments.dart';
import 'chat/room_adapter.dart';
import 'groups/group_info_page.dart';
import 'plugins/plugin_contract.dart';
import 'plugins/plugin_host.dart';

/// One chat of a connected messenger, drawn by the same screen as a Decillion direct chat
/// ([RoomChat]): the same bubbles, composer, attachments, voice notes, replies, reactions,
/// menus, typing line, agent work and scrolling. What differs is where the chat lives: the
/// messages and what can be done to them come from the network, through [BridgedChatActions],
/// and each chat has a twin room on Decillion's side (the node's `agent_open`) that carries its
/// agents, desk, routines and work, exactly as a direct chat's room does.
///
/// Mentioning an agent (`@name`) in a message is sent to the network as written; the node runs
/// that agent and sends its answer as the person's own message, headed by who wrote it.
/// "Ask an agent" in the header asks privately: the answer is for the person to read.
///
/// What each network can do comes from the chat's own capabilities, so a button the network
/// cannot honour is not there.
class BridgedRoomPage extends StatefulWidget {
  const BridgedRoomPage({
    super.key,
    required this.dependencies,
    required this.repo,
    required this.api,
    required this.chatId,
    this.agents,
    this.platformName,
    this.plugins,
    this.richHost = const AgentRichHost(),
    this.deskBuilder,
    this.openUrl,
    this.embedded = false,
  });

  final AppDependencies dependencies;
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final AgentApi? agents;
  final String? platformName;
  final MessengerPluginHost? plugins;
  final AgentRichHost richHost;
  final Widget Function(BuildContext context, String spaceId, String roomId, String title)? deskBuilder;
  final Future<void> Function(Uri url)? openUrl;
  final bool embedded;

  @override
  State<BridgedRoomPage> createState() => _BridgedRoomPageState();
}

class _BridgedRoomPageState extends State<BridgedRoomPage> {
  /// What was typed and not sent, per chat, until the app closes.
  static final Map<String, String> _drafts = {};

  final _input = TextEditingController();
  final _chrome = RoomChatChrome();
  final ValueNotifier<double> _collapse = ValueNotifier(0);
  late final BridgedChatActions _actions = BridgedChatActions(repo: widget.repo, api: widget.api, chatId: widget.chatId);
  AgentChatController? _agent;
  List<Bot> _mentionable = const [];
  String _botsFor = '';
  late final int _unreadAtOpen;
  String _lastSeen = '';
  bool _prefetching = false;

  BridgedChat? get _chat => widget.repo.chat(widget.chatId);

  String get _platformName {
    if (widget.platformName != null) return widget.platformName!;
    final chat = _chat;
    for (final p in widget.repo.platforms) {
      if (p.id == chat?.platform) return p.name;
    }
    return chat?.platform ?? context.l10n.theChat;
  }

  @override
  void initState() {
    super.initState();
    _unreadAtOpen = _chat?.unread ?? 0;
    _input.text = _drafts[widget.chatId] ?? '';
    _input.addListener(_saveDraft);
    widget.repo.addListener(_changed);
    widget.plugins?.addListener(_redraw);
    widget.repo.watch(widget.chatId);
    unawaited(widget.repo.openChat(widget.chatId));
    unawaited(widget.plugins?.ensureLoaded().then((_) => _loadEntries()));
    final chat = _chat;
    final agents = widget.agents;
    if (agents != null && chat != null) {
      _agent = AgentChatController(agents, platform: chat.platform, chatId: chat.id)..addListener(_agentChanged);
      unawaited(_agent!.load());
    }
  }

  @override
  void dispose() {
    widget.repo.removeListener(_changed);
    widget.plugins?.removeListener(_redraw);
    widget.repo.watch(null);
    _agent?.dispose();
    _input.removeListener(_saveDraft);
    _input.dispose();
    _collapse.dispose();
    super.dispose();
  }

  void _saveDraft() {
    if (_input.text.trim().isEmpty) {
      _drafts.remove(widget.chatId);
    } else {
      _drafts[widget.chatId] = _input.text;
    }
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  /// The twin room became known: the agents that can be mentioned are the ones in it.
  void _agentChanged() {
    if (!mounted) return;
    final a = _agent;
    // A chat that runs on the device is never seen by the node, so it cannot run a mention: the @ list stays empty there
    // rather than let "@agent …" go to the network as plain text.
    if (a != null && a.hasDesk && _botsFor != a.spaceId && !isLocalChat(widget.chatId)) {
      _botsFor = a.spaceId;
      unawaited(_loadMentionable(a.spaceId));
    }
    setState(() {});
  }

  Future<void> _loadMentionable(String spaceId) async {
    final service = widget.dependencies.service;
    try {
      final out = <Bot>[];
      final assistant = await service.fetchDmAssistant();
      if (assistant != null) out.add(assistant);
      for (final b in await service.fetchSpaceBots(spaceId)) {
        if (b.isAgent && !out.any((o) => o.id == b.id || o.accountId == b.accountId)) out.add(b);
      }
      if (mounted) setState(() => _mentionable = out);
    } catch (_) {
      // Without them the @ button says there are none; the chat itself works.
    }
  }

  void _changed() {
    if (!mounted) return;
    setState(() {});
    final msgs = widget.repo.messagesOf(widget.chatId);
    if (msgs.isNotEmpty && msgs.last.id != _lastSeen) {
      final newest = msgs.last;
      final first = _lastSeen.isEmpty;
      _lastSeen = newest.id;
      // A message that arrives while the chat is open is read.
      if (!first && !newest.sender.me) unawaited(widget.repo.markRead(widget.chatId));
    }
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _errorText(Object e) => e is GatewayException ? e.message : '$e';

  Future<void> _openUrl(Uri u) async {
    try {
      if (widget.openUrl != null) {
        await widget.openUrl!(u);
      } else {
        await launchUrl(u, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      _snack(context.l10n.couldNotOpenThatLink);
    }
  }

  // ── sending ────────────────────────────────────────────────────────────────

  Future<void> _send(String body, List<String> mentions, List<String> attachments, {String replyTo = ''}) async {
    final chat = _chat;
    if (chat == null) return;
    final files = [for (final id in attachments) if (_actions.pending[id] != null) _actions.pending[id]!];
    try {
      var reply = replyTo;
      var captioned = false;
      for (final f in files) {
        var w = 0, h = 0;
        if (f.mime.startsWith('image/')) (w, h) = await _imageSize(f.bytes!);
        final caption = files.length == 1 && chat.caps.caption && body.isNotEmpty;
        await widget.repo.sendMedia(chat.id, f.bytes!, name: f.name, mime: f.mime, caption: caption ? body : '', replyTo: reply, voice: f.voice, width: w, height: h, durationMs: f.durationMs);
        captioned = captioned || caption;
        reply = '';
        _actions.pending.remove(f.id);
      }
      if (body.isNotEmpty && !captioned) await widget.repo.send(chat.id, body, replyTo: reply);
      _drafts.remove(widget.chatId);
    } catch (e) {
      _snack(_errorText(e));
      rethrow;
    }
  }

  static Future<(int, int)> _imageSize(Uint8List bytes) async {
    try {
      final codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      final size = (frame.image.width, frame.image.height);
      frame.image.dispose();
      codec.dispose();
      return size;
    } catch (_) {
      return (0, 0);
    }
  }

  Future<void> _edit(RoomMessage m, String body) async {
    try {
      await widget.repo.send(widget.chatId, body, editOf: m.id);
    } catch (e) {
      _snack(_errorText(e));
      rethrow;
    }
  }

  Future<void> _delete(RoomMessage m) async {
    try {
      await widget.repo.deleteMessage(widget.chatId, m.id);
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  Future<void> _newPoll() async {
    final chat = _chat;
    if (chat == null) return;
    final draft = await showPollForm(context, chat.caps);
    if (draft == null || !mounted) return;
    try {
      await widget.repo.startPoll(chat.id, question: draft.question, answers: draft.answers, maxSelections: draft.multiple ? draft.answers.length : 1, hidden: draft.hidden);
    } on GatewayException catch (e) {
      _snack(e.message);
    }
  }

  // ── what a plugin asked for ───────────────────────────────────────────────

  Future<void> _onPlugin(BridgedMessage m, String handler, Map<String, dynamic> data) async {
    final chat = _chat;
    final host = widget.plugins;
    if (chat == null || host == null) return;
    final actions = await host.act(handler, data, m, chat);
    for (final a in actions) {
      if (!mounted) return;
      await _run(a, m);
    }
  }

  Future<void> _run(PluginAction a, BridgedMessage? m) async {
    final chat = _chat;
    if (chat == null) return;
    try {
      switch (a) {
        case PluginVote(:final poll, :final answers):
          await widget.repo.vote(chat.id, poll, answers);
        case PluginOpenUrl(:final url):
          await _openUrl(url);
        case PluginCopy(:final text, :final toast):
          await Clipboard.setData(ClipboardData(text: text));
          _snack(toast.isEmpty ? context.l10n.copied : toast);
        case PluginDialog():
          if (chat.caps.poll) await _newPoll();
        case PluginReact(:final message, :final key):
          final target = widget.repo.messagesOf(chat.id).where((x) => x.id == message).firstOrNull ?? m;
          if (target != null) await _actions.react(roomMessageOf(target), key);
      }
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  void _prefetch(List<BridgedMessage> msgs, BridgedChat chat) {
    final host = widget.plugins;
    if (host == null || _prefetching) return;
    final todo = [for (final m in msgs.reversed) if (!host.known(m, chat)) m].take(60).toList();
    if (todo.isEmpty) return;
    _prefetching = true;
    unawaited(host.prefetch(todo, chat).catchError((Object _) {}).whenComplete(() {
      _prefetching = false;
      if (mounted) setState(() {});
    }));
  }

  /// What the network's plugins add to the attach menu, asked once when the chat opens.
  List<ComposerEntry> _entries = const [];

  Future<void> _loadEntries() async {
    final chat = _chat;
    final host = widget.plugins;
    if (chat == null || host == null) return;
    try {
      final all = await host.composerEntries(chat);
      // The sheet has its own Poll tile wherever the chat takes polls, and the generic plugin offers
      // the same dialog: one tile for it, not two.
      final keep = [for (final e in all) if (!(chat.caps.poll && e.action is PluginDialog && (e.action as PluginDialog).kind == 'poll')) e];
      if (mounted) setState(() => _entries = keep);
    } catch (_) {
      // The menu just has no extras.
    }
  }

  // ── agents ─────────────────────────────────────────────────────────────────

  Future<void> _ask() async {
    final chat = _chat;
    final agent = _agent;
    if (chat == null || agent == null) return;
    if (!chat.agentAccess) {
      final ok = await showAgentConsent(context, platformName: _platformName, chatTitle: chat.title);
      if (!ok || !mounted) return;
      try {
        await widget.repo.setAgentAccess(chat.id, true);
      } on GatewayException catch (e) {
        _snack(e.message);
        return;
      }
    }
    if (!mounted) return;
    final choice = await showAskAgentSheet(context, platformName: _platformName, agents: agent.choices);
    if (choice == null) return;
    final messages = widget.repo.messagesOf(chat.id);
    final shown = agentContextFor(chat, _platformName, messages);
    final n = (shown['messages'] as List).length;
    await agent.ask(choice.instruction, shown, agent: choice.agent, computer: choice.computer, about: context.l10n.theLatestMessages(n));
    if (agent.error != null && mounted) _snack(agent.error!);
  }

  Future<void> _followUp(AgentExchange from, String text) async {
    final chat = _chat;
    final agent = _agent;
    if (chat == null || agent == null || text.trim().isEmpty) return;
    if (!chat.agentAccess) {
      _snack(context.l10n.yourAgentsCanNoLongerRead);
      return;
    }
    final shown = agentContextFor(chat, _platformName, widget.repo.messagesOf(chat.id));
    await agent.ask(text.trim(), shown, agent: from.agentId, computer: from.computer, about: context.l10n.yourAnswer2);
    if (agent.error != null && mounted) _snack(agent.error!);
  }

  Future<void> _sendAsMe(String text) async {
    try {
      await widget.repo.send(widget.chatId, text);
    } on GatewayException catch (e) {
      _snack(e.message);
    }
  }

  Future<void> _revoke() async {
    await widget.repo.setAgentAccess(widget.chatId, false);
    if (mounted) _snack(context.l10n.yourAgentsCanNoLongerRead);
  }

  Future<void> _openDesk(BridgedChat chat) async {
    final agent = _agent;
    final build = widget.deskBuilder;
    if (agent == null || build == null || !agent.hasDesk) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (ctx) => Scaffold(
        appBar: AppBar(title: Text(context.l10n.agentDesk(chat.title)), bottom: PreferredSize(preferredSize: const Size.fromHeight(24), child: Padding(padding: const EdgeInsets.only(bottom: 6), child: Text(onlyYouNotice(_platformName), style: Theme.of(ctx).textTheme.labelSmall)))),
        body: build(ctx, agent.spaceId, agent.roomId, chat.title),
      ),
    ));
  }

  Future<void> _openGroup(BridgedChat chat) async {
    final platform = widget.repo.platforms.where((p) => p.id == chat.platform).firstOrNull;
    final r = await Navigator.of(context).push<String>(MaterialPageRoute(
      builder: (_) => GroupInfoPage(repo: widget.repo, api: widget.api, chatId: chat.id, platform: platform),
    ));
    if (r == leftGroup && mounted) Navigator.of(context).pop();
  }

  Future<void> _chatPref(BridgedChat chat, String what) async {
    try {
      if (what == 'pin') {
        await widget.repo.setChatPrefs(chat.id, pinned: !chat.pinned);
      } else if (what == 'mute') {
        await widget.repo.setChatPrefs(chat.id, muted: !chat.muted);
      } else if (what == 'clear') {
        final ok = await confirmAppAction(
          context,
          icon: Icons.cleaning_services_outlined,
          title: context.l10n.clearChatHere,
          message: context.l10n.clearChatHereMessage(_platformName),
          action: context.l10n.clearAction,
          destructive: true,
        );
        if (!ok || !mounted) return;
        await widget.repo.setChatPrefs(chat.id, clear: true);
      }
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  // ── build ──────────────────────────────────────────────────────────────────

  static const _expandedWide = 132.0;
  static const _expandedTight = 64.0;
  static const _collapsedBar = 56.0;

  /// The header is big only at the very start of the conversation and shrinks to a slim bar as the
  /// person comes back down to the latest messages, like the Decillion chats.
  bool _onScrollNote(ScrollNotification n) {
    if (n.depth != 0 || n.metrics.axis != Axis.vertical) return false;
    final next = ((n.metrics.maxScrollExtent - n.metrics.pixels) / 120).clamp(0.0, 1.0);
    final now = _collapse.value;
    if ((next - now).abs() > 0.02 || (next != now && (next == 0 || next == 1))) _collapse.value = next;
    return false;
  }

  List<RoomChatEntry> _extras(BridgedChat chat, List<BridgedMessage> msgs) {
    final agent = _agent;
    final out = <RoomChatEntry>[];
    if (agent != null) {
      for (final e in agent.exchanges) {
        out.add(RoomChatEntry(
          id: e.runId,
          at: e.startedAt,
          child: AgentExchangeCard(
            exchange: e,
            platformName: _platformName,
            onCancel: () => unawaited(agent.cancel(e)),
            onAnswer: (a) => unawaited(agent.answer(e, a)),
            onUseAsDraft: (t) => _input.text = t,
            onSendAsMe: _sendAsMe,
            host: widget.richHost.inThread(agent.spaceId, agent.roomId),
            latest: agent.exchanges.isNotEmpty && agent.exchanges.last.runId == e.runId,
            onFollowUp: (t) => unawaited(_followUp(e, t)),
          ),
        ));
      }
    }
    if (_unreadAtOpen > 0 && msgs.isNotEmpty) {
      final others = [for (final m in msgs) if (!m.sender.me) m];
      if (others.isNotEmpty) {
        final first = others.length >= _unreadAtOpen ? others[others.length - _unreadAtOpen] : others.first;
        out.add(RoomChatEntry(id: 'unread', at: DateTime.fromMillisecondsSinceEpoch(first.ts - 1), child: _UnreadDivider(count: _unreadAtOpen)));
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    if (chat == null) {
      return Scaffold(appBar: PageAppBar(title: const SizedBox.shrink()), body: Center(child: Text(context.l10n.thisChatIsNotAvailable)));
    }
    final msgs = widget.repo.messagesOf(chat.id);
    _prefetch(msgs, chat);
    final rooms = [for (final m in msgs) roomMessageOf(m)];
    final byId = {for (final m in msgs) m.id: m};
    final repo = widget.repo;
    final typing = repo.typingIn(chat.id);
    return Scaffold(
      body: LayoutBuilder(builder: (context, box) {
        final tight = box.maxWidth < 420;
        final topPad = MediaQuery.paddingOf(context).top;
        final expanded = tight ? _expandedTight : _expandedWide;
        final agent = _agent;
        return Stack(children: [
          Positioned.fill(
            child: Column(children: [
              if (chat.request) _Notice(icon: Icons.mark_email_unread_outlined, text: context.l10n.thisIsAMessageRequestNothing),
              Expanded(
                child: NotificationListener<ScrollNotification>(
                  onNotification: _onScrollNote,
                  child: RoomChat(
                    room: chat.title,
                    messages: rooms,
                    me: bridgedMe,
                    dependencies: widget.dependencies,
                    spaceId: agent?.spaceId ?? '',
                    roomId: agent?.roomId ?? '',
                    actions: _actions,
                    mentionable: _mentionable,
                    onSend: _send,
                    onEdit: _edit,
                    onDelete: _delete,
                    onTyping: () => unawaited(repo.typing(chat.id, on: true)),
                    typing: typing,
                    composerNotice: chat.blocked ? context.l10n.youBlockedThisChat : null,
                    chrome: _chrome,
                    inputController: _input,
                    bare: true,
                    flat: true,
                    showListHeader: false,
                    topContentInset: topPad + expanded,
                    hint: context.l10n.message3(_platformName),
                    hasMore: repo.hasOlder(chat.id),
                    loading: msgs.isEmpty && repo.error == null,
                    onLoadOlder: () => unawaited(repo.loadOlder(chat.id)),
                    memberNames: {for (final m in msgs) if (!m.sender.me && m.sender.id.isNotEmpty) m.sender.id: m.sender.name.isEmpty ? m.sender.id : m.sender.name},
                    extraEntries: _extras(chat, msgs),
                    attachExtras: [
                      if (chat.caps.poll) RoomChatAttachOption(icon: Icons.poll_outlined, label: context.l10n.poll, onTap: () => unawaited(_newPoll())),
                      for (final e in _entries) RoomChatAttachOption(icon: Icons.extension_rounded, label: e.label, onTap: () => unawaited(_run(e.action, null))),
                    ],
                    bodyBuilder: (context, m, fg) {
                      final b = byId[m.id];
                      if (b == null) return null;
                      return bridgedBody(context, b, fg, api: widget.api, slots: widget.plugins?.peek(b, chat), onOpenLink: (u) => unawaited(_openUrl(u)), onPluginEvent: (h, d) => unawaited(_onPlugin(b, h, d)));
                    },
                  ),
                ),
              ),
            ]),
          ),
          Positioned(
            top: topPad,
            left: 0,
            right: 0,
            child: ValueListenableBuilder<double>(
              valueListenable: _collapse,
              builder: (context, collapse, _) => _bar(chat, expanded + (_collapsedBar - expanded) * collapse, tight),
            ),
          ),
        ]);
      }),
    );
  }

  Widget _bar(BridgedChat chat, double height, bool tight) {
    final scheme = Theme.of(context).colorScheme;
    final typing = widget.repo.typingIn(chat.id);
    final subtitle = typing.isNotEmpty
        ? context.l10n.typing(typing.join(', '), typing.length == 1 ? 'is' : 'are')
        : (chat.kind != 'dm' && chat.members > 0 ? '${chat.members} members · $_platformName' : _platformName);
    final summary = summaryOfBridged(chat, imageUrl: widget.api.mediaUrlNow(chat.avatar) ?? '');
    final canBack = !widget.embedded && (ModalRoute.of(context)?.canPop ?? false);
    return FloatingChatHeader(
      height: height,
      collapse: _collapse.value,
      title: chat.title,
      subtitle: subtitle,
      subtitleKey: const ValueKey('chat-subtitle'),
      subtitleColor: typing.isNotEmpty ? scheme.primary : null,
      subtitleWhenTight: true,
      pinSubtitle: typing.isNotEmpty,
      titleKey: const ValueKey('chat-title'),
      onTap: chat.kind == 'dm' ? null : () => unawaited(_openGroup(chat)),
      avatarBuilder: (size) => ChatAvatar(chat: summary, radius: size / 2),
      leading: canBack ? IconButton(tooltip: context.l10n.back, icon: const Icon(Icons.arrow_back_rounded), onPressed: () => Navigator.of(context).maybePop()) : null,
      actions: [
        IconButton(tooltip: context.l10n.work, visualDensity: VisualDensity.compact, onPressed: () => _chrome.openWork?.call(), icon: const Icon(Icons.history_rounded)),
        IconButton(tooltip: context.l10n.routines, visualDensity: VisualDensity.compact, onPressed: () => _chrome.openRoutines?.call(), icon: const Icon(Icons.schedule_rounded)),
        PopupMenuButton<String>(
          key: const ValueKey('chat-more'),
          tooltip: MaterialLocalizations.of(context).showMenuTooltip,
          onSelected: (v) => unawaited(_chatPref(chat, v)),
          itemBuilder: (_) => [
            PopupMenuItem(value: 'pin', child: Text(chat.pinned ? context.l10n.unpinChat : context.l10n.pinChat)),
            PopupMenuItem(value: 'mute', child: Text(chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat)),
            PopupMenuItem(value: 'clear', child: Text(context.l10n.clearChatHere)),
          ],
        ),
        if (_agent != null)
          PopupMenuButton<String>(
            tooltip: context.l10n.agents,
            icon: Icon(chat.agentAccess ? Icons.auto_awesome_rounded : Icons.auto_awesome_outlined),
            onSelected: (v) {
              if (v == 'ask') unawaited(_ask());
              if (v == 'revoke') unawaited(_revoke());
              if (v == 'clear') unawaited(_agent!.clear());
              if (v == 'desk') unawaited(_openDesk(chat));
            },
            itemBuilder: (_) => [
              PopupMenuItem(enabled: false, child: Text(chat.agentAccess ? context.l10n.yourAgentsMayReadThisChat : context.l10n.agentsHaveNoAccessToThis)),
              PopupMenuItem(value: 'ask', child: Text(context.l10n.askAnAgent)),
              if (widget.deskBuilder != null && (_agent?.hasDesk ?? false)) PopupMenuItem(value: 'desk', child: Text(context.l10n.agentDesk2)),
              if (chat.agentAccess) PopupMenuItem(value: 'revoke', child: Text(context.l10n.stopAgentsReadingThisChat)),
              if (_agent?.exchanges.isNotEmpty ?? false) PopupMenuItem(value: 'clear', child: Text(context.l10n.clearWhatIAskedAgentsHere)),
            ],
          ),
      ],
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});
  final IconData icon;
  final String text;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Container(
      width: double.infinity,
      color: s.secondaryContainer,
      padding: EdgeInsets.fromLTRB(AppSpacing.md, MediaQuery.paddingOf(context).top + 140, AppSpacing.md, AppSpacing.xs),
      child: Row(children: [
        Icon(icon, size: 18, color: s.onSecondaryContainer),
        const SizedBox(width: AppSpacing.xs),
        Expanded(child: Text(text, style: TextStyle(color: s.onSecondaryContainer, fontSize: 13))),
      ]),
    );
  }
}

class _UnreadDivider extends StatelessWidget {
  const _UnreadDivider({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('unread-divider'),
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.md),
      child: Row(children: [
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm), child: Text(count == 1 ? context.l10n.n1UnreadMessage : context.l10n.unreadMessages(count), style: TextStyle(color: s.primary, fontSize: 12, fontWeight: FontWeight.w700))),
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
      ]),
    );
  }
}
