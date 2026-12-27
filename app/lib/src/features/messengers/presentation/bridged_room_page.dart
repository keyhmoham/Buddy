import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../../data/messenger_plugins/plugin_contract.dart';
import '../../../data/messenger_plugins/plugin_host.dart';
import '../../../data/providers.dart';
import '../../../data/repositories/agent_overlay_repository.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/repositories/my_places.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/layout/feature_visibility.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/found_at.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/messenger_group.dart';
import '../../../domain/models/messenger_message.dart';
import '../../../domain/models/room_message.dart';
import '../../../shared/library_presence.dart';
import '../../conversation/data/chat_helpers.dart';
import '../../conversation/presentation/widgets/body_framing.dart';
import '../../conversation/presentation/widgets/room_chat.dart';
import '../../conversation/presentation/widgets/room_chat_chrome.dart';
import '../../desk_host/presentation/chat_shell.dart';
import '../../tools/presentation/connect/add_app.dart';
import '../../tools/presentation/connect/mcp_connect_dialog.dart';
import '../../workspace/presentation/workspace_library.dart';
import 'agent_reply.dart';
import 'agent_widgets.dart';
import 'bridged_summary.dart';
import 'chat/attachments.dart';
import 'chat/bot_widgets.dart';
import 'chat/contact_picker.dart';
import 'chat/location_picker.dart';
import 'chat/message_ops.dart';
import 'chat/people_names.dart';
import 'chat/room_adapter.dart';
import 'chat_clear.dart';
import 'chat_media_list.dart';
import 'chat_search_screen.dart';
import 'found/found_page.dart';
import 'found/found_sheets.dart';
import 'found/messenger_links.dart';
import 'found/network_search.dart';
import 'mini_app/mini_app_page.dart';
import 'mini_app/telegram_links.dart';
import 'profile/chat_profile.dart';
import 'profile/group_profile.dart';

part 'bridged_room_page/agents.dart';
part 'bridged_room_page/bots.dart';
part 'bridged_room_page/library.dart';
part 'bridged_room_page/sending.dart';
part 'bridged_room_page/state.dart';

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
class BridgedRoomPage extends ConsumerStatefulWidget {
  const BridgedRoomPage({
    super.key,
    required this.repo,
    required this.api,
    required this.chatId,
    this.agents,
    this.platformName,
    this.plugins,
    this.richHost = const AgentRichHost(),
    this.openUrl,
    this.embedded = false,
  });
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final AgentApi? agents;
  final String? platformName;
  final MessengerPluginHost? plugins;
  final AgentRichHost richHost;
  final Future<void> Function(Uri url)? openUrl;
  final bool embedded;

  @override
  ConsumerState<BridgedRoomPage> createState() => _BridgedRoomPageState();
}

class _BridgedRoomPageState extends _BridgedRoomPageBase
    with _BridgedRoomPageSending, _BridgedRoomPageAgents, _BridgedRoomPageBots, _BridgedRoomPageLibrary {
  /// The page of another chat of the same account.
  Widget _pageOf(String id) => PlaceAccent(
    ColorProps.chat,
    child: BridgedRoomPage(
      repo: widget.repo,
      api: widget.api,
      chatId: id,
      agents: widget.agents,
      platformName: widget.platformName,
      plugins: widget.plugins,
      richHost: widget.richHost,
      openUrl: widget.openUrl,
    ),
  );

  /// A thread started under a message is a chat of its own: it opens next to this one.
  @override
  void _openThread(String id) {
    if (!mounted || widget.repo.chat(id) == null) return;
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => _pageOf(id))));
  }

  @override
  BridgedChat? get _chat => widget.repo.chat(widget.chatId);

  /// Set while the chat is only looked at, from a search, and can be joined.
  @override
  Future<String> Function()? get _join => widget.repo.visitOf(widget.chatId)?.join;

  Future<void> _joinChat() async {
    final join = _join;
    if (join == null || _joining) return;
    setState(() => _joining = true);
    try {
      final id = await join();
      if (!mounted) return;
      if (id.isNotEmpty && id != widget.chatId && widget.repo.chat(id) != null) {
        // The network gave the joined chat another id: the page follows it.
        await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => _pageOf(id)));
        return;
      }
    } catch (e) {
      say(_errorText(e));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  /// Whether the other person is around, for the line under their name.
  Future<void> _loadPresence() async {
    final chat = _chat;
    if (chat == null || chat.kind != 'dm' || isLocalChat(chat.id)) return;
    try {
      final p = await widget.api.profile(chat.id);
      if (mounted && (p.presence?.known ?? false)) setState(() => _presence = p.presence);
    } on GatewayException {
      // The header says the network's name instead.
    }
  }

  @override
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
    // The Work and Routines entries of the bar follow what the chat's room has.
    _chrome.addListener(_redraw);
    FeatureVisibility.listenable.addListener(_redraw);
    _unreadAtOpen = _chat?.unread ?? 0;
    _input.text = _drafts[widget.chatId] ?? '';
    _input.addListener(_saveDraft);
    widget.repo.addListener(_changed);
    widget.plugins?.addListener(_redraw);
    // The chat follows the live feed even when the Chats list that normally keeps it running is not on screen.
    widget.repo.retainLive();
    widget.repo.watch(widget.chatId);
    final target = widget.repo.takeGoTo(widget.chatId);
    unawaited(widget.repo.openChat(widget.chatId).then((_) => target == null ? null : _goTo(target)));
    unawaited(widget.plugins?.ensureLoaded().then((_) => _loadEntries()));
    unawaited(_loadPresence());
    _makeAgent();
  }

  Future<void> _searchChat() async {
    final m = await Navigator.of(context).push<BridgedMessage>(
      MaterialPageRoute(
        builder: (_) => ChatSearchScreen(repo: widget.repo, api: widget.api, chatId: widget.chatId),
      ),
    );
    if (m != null && mounted) await _goTo(m);
  }

  @override
  Future<bool> _openHere(Uri u) async {
    final api = widget.api;
    if (api is! MessengerFinder || messengerLinkOf(u) == null) return false;
    final links = _links ??= NetworkSearch(widget.repo, api as MessengerFinder);
    return foundActions(links).openLink(context, u, login: _chat?.loginId ?? '');
  }

  @override
  void dispose() {
    _links?.dispose();
    _chrome.removeListener(_redraw);
    FeatureVisibility.listenable.removeListener(_redraw);
    widget.repo.removeListener(_changed);
    widget.plugins?.removeListener(_redraw);
    widget.repo.watch(null);
    widget.repo.releaseLive();
    _agent?.dispose();
    _input.removeListener(_saveDraft);
    _input.dispose();
    super.dispose();
  }

  void _redraw() {
    if (mounted) setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    _makeAgent();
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

  @override
  @override
  String _errorText(Object e) => e is GatewayException ? e.message : '$e';

  /// The profile of the chat, or of one person seen in it ([userId]); a group's page also manages the group.
  Future<void> _openProfile(BridgedChat chat, {String userId = ''}) async {
    final r = await openChatProfile(
      context,
      repo: widget.repo,
      api: widget.api,
      chatId: chat.id,
      userId: userId,
      onMessage: _openDirect,
    );
    if (r == leftGroup && mounted) Navigator.of(context).pop();
  }

  /// Opens the direct chat made from a participant's profile.
  Future<void> _openDirect(String chatId) async {
    var chat = widget.repo.chat(chatId);
    if (chat == null) {
      // A chat with nothing in it yet is not in the network's list: it is read by itself.
      try {
        chat = await widget.api.chat(chatId);
      } on GatewayException catch (e) {
        say(e.message);
        return;
      }
      if (chat == null) {
        return say(
          inLanguage(
            'The chat was made, but is not here yet. Try again in a moment.',
            'گفتگو ساخته شد ولی هنوز نرسیده است. کمی بعد دوباره امتحان کنید.',
          ),
        );
      }
      widget.repo.visit(Visit(chat));
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(builder: (_) => _pageOf(chatId)));
  }

  Future<void> _chatPref(BridgedChat chat, String what) async {
    try {
      if (what == 'pin') {
        await widget.repo.setChatPrefs(chat.id, pinned: !chat.pinned);
      } else if (what == 'mute') {
        await widget.repo.setChatPrefs(chat.id, muted: !chat.muted);
      } else if (what == 'clear') {
        final said = await clearBridgedChat(context, widget.repo, chat, _platformName);
        if (said != null) say(said);
      }
    } catch (e) {
      say(_errorText(e));
    }
  }

  List<RoomChatEntry> _extras(BridgedChat chat, List<BridgedMessage> msgs) {
    final agent = _agent;
    final out = <RoomChatEntry>[];
    if (agent != null) {
      for (final e in agent.exchanges) {
        out.add(
          RoomChatEntry(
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
          ),
        );
      }
    }
    if (_unreadAtOpen > 0 && msgs.isNotEmpty) {
      final others = [
        for (final m in msgs)
          if (!m.sender.me) m,
      ];
      if (others.isNotEmpty) {
        final first = others.length >= _unreadAtOpen ? others[others.length - _unreadAtOpen] : others.first;
        out.add(
          RoomChatEntry(
            id: 'unread',
            at: DateTime.fromMillisecondsSinceEpoch(first.ts - 1),
            child: _UnreadDivider(count: _unreadAtOpen),
          ),
        );
      }
    }
    return out;
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    if (chat == null) {
      return Scaffold(
        appBar: PageAppBar(title: const SizedBox.shrink()),
        body: Center(child: Text(context.l10n.thisChatIsNotAvailable)),
      );
    }
    final msgs = widget.repo.messagesOf(chat.id);
    _prefetch(msgs, chat);
    final rooms = [for (final m in msgs) roomMessageOf(m)];
    final byId = {for (final m in msgs) m.id: m};
    final repo = widget.repo;
    final agent = _agent;
    final summary = summaryOfBridged(chat, imageUrl: widget.api.mediaUrl(chat.avatar) ?? '');
    return ChatShell(
      controller: _shell,
      embedded: widget.embedded,
      chatOnly: _join != null,
      title: chat.title,
      subtitle: bridgedStatusLine(context, chat, _platformName, _presence),
      onTitleTap: isLocalChat(chat.id) ? null : () => unawaited(_openProfile(chat)),
      avatarBuilder: (size) => bridgedFace(chat, summary, size),
      spaceId: agent?.spaceId ?? '',
      roomId: agent?.roomId ?? '',
      actions: _join != null
          ? [
              // A chat that is only looked at has no menu.
              IconButton(
                key: const ValueKey('search-chat'),
                tooltip: inlineText(context, 'Search', 'جستجو'),
                visualDensity: VisualDensity.compact,
                onPressed: () => unawaited(_searchChat()),
                icon: const Icon(AppIcons.search),
              ),
            ]
          : [
              if (_chrome.showWork)
                IconButton(
                  tooltip: context.l10n.work,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _chrome.openWork?.call(),
                  icon: const Icon(AppIcons.history),
                ),
              if (_chrome.showRoutines)
                IconButton(
                  tooltip: context.l10n.routines,
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _chrome.openRoutines?.call(),
                  icon: const Icon(AppIcons.clock),
                ),
            ],
      menu: _join != null ? null : _menu(chat),
      library: (context, {bool card = false}) => _library(chat, card: card),
      chat: (context, topInset) => RoomChat(
        room: chat.title,
        messages: rooms,
        me: bridgedMe,
        spaceId: agent?.spaceId ?? '',
        roomId: agent?.roomId ?? '',
        actions: _actions,
        mentionable: _helpersIn(ref)?.agents ?? const [],
        onSend: _send,
        onEdit: _edit,
        onDelete: _delete,
        onAvatarTap: isLocalChat(chat.id)
            ? null
            : (m) {
                final who = byId[m.id]?.sender;
                if (who != null && !who.me && who.id.isNotEmpty) {
                  unawaited(_openProfile(chat, userId: chat.kind == 'dm' ? '' : who.id));
                }
              },
        onTyping: () => unawaited(repo.typing(chat.id, on: true)),
        typing: typingNames(repo.typingIn(chat.id), chat, context.l10n.someone),
        composerBar: _join == null
            ? null
            : _JoinBar(kind: chat.kind, busy: _joining, onJoin: () => unawaited(_joinChat())),
        composerNotice: _join != null
            ? context.l10n.joinToSendMessages
            : chat.blocked
            ? context.l10n.youBlockedThisChat
            : (chat.caps.noSend
                  ? noSendNotice(context, chat.caps.noSendWhy)
                  : (chat.request ? context.l10n.thisIsAMessageRequestNothing : null)),
        chrome: _chrome,
        inputController: _input,
        bare: true,
        flat: true,
        showListHeader: false,
        topContentInset: topInset,
        twoPeople: chat.kind == 'dm',
        hint: chat.kind == 'dm'
            ? inlineText(context, 'Message', 'پیام')
            : inlineText(context, 'Message ${chat.title}', 'پیام به ${chat.title}'),
        subtitle: _platformName,
        hasMore: repo.hasOlder(chat.id),
        loading: msgs.isEmpty && repo.isOpening(chat.id),
        loadError: repo.openError(chat.id),
        onRetryLoad: () => unawaited(repo.retryOpen(chat.id)),
        onLoadOlder: () => unawaited(repo.loadOlder(chat.id)),
        memberNames: bridgedMemberNames(msgs, chat, context.l10n.someone),
        extraEntries: _extras(chat, msgs),
        attachExtras: [
          if (chat.caps.botCommands && (widget.repo.botOf(chat.id)?.menuUrl.isNotEmpty ?? false))
            RoomChatAttachOption(
              icon: AppIcons.layoutGrid,
              label: widget.repo.botOf(chat.id)!.menuText.isEmpty
                  ? context.l10n.botMenu
                  : widget.repo.botOf(chat.id)!.menuText,
              onTap: () => unawaited(_openBotMenu(chat)),
            ),
          if (chat.caps.location)
            RoomChatAttachOption(
              icon: AppIcons.mapPin,
              label: context.l10n.sendLocation,
              onTap: () => unawaited(_sendLocation()),
            ),
          if (chat.caps.contact)
            RoomChatAttachOption(
              icon: AppIcons.person,
              label: context.l10n.sendContact,
              onTap: () => unawaited(_sendContact()),
            ),
          if (chat.caps.poll)
            RoomChatAttachOption(icon: AppIcons.chartBar, label: context.l10n.poll, onTap: () => unawaited(_newPoll())),
          for (final e in _entries)
            RoomChatAttachOption(icon: AppIcons.puzzle, label: e.label, onTap: () => unawaited(_run(e.action, null))),
        ],
        linkPreviews: !isLocalChat(chat.id),
        botCommands: chat.caps.botCommands ? botPromptCommands(widget.repo.botOf(chat.id)) : const [],
        keyboardPanel: _keyboardBar(chat),
        sendMenu: _sendMenu(chat),
        onSendOption: _sendOption,
        bodyBuilder: (context, m, fg) {
          final b = byId[m.id];
          if (b == null) return null;
          return bridgedBody(
            context,
            b,
            fg,
            api: widget.api,
            slots: widget.plugins?.peek(b, chat),
            onOpenLink: (u) => unawaited(_openUrl(u)),
            onPluginEvent: (h, d) => unawaited(_onPlugin(b, h, d)),
            onButton: chat.caps.buttons ? (btn) => unawaited(_pressButton(b, btn)) : null,
            pressing: _pressing,
            framing: framingOf(b, slots: widget.plugins?.peek(b, chat)),
          );
        },
        bodyFraming: (m) {
          final b = byId[m.id];
          return b == null ? BodyFraming.none : framingOf(b, slots: widget.plugins?.peek(b, chat));
        },
      ),
    );
  }

  /// The direct chat's own options menu (same widget, same rows), with what a network chat adds.
  Widget _menu(BridgedChat chat) => AppPopupMenuButton<String>(
    tooltip: context.l10n.chatOptions,
    icon: const Icon(AppIcons.more),
    onSelected: (v) {
      if (v == 'search') unawaited(_searchChat());
      if (v == 'ask') unawaited(_ask());
      if (v == 'forget') unawaited(_agent!.clear());
      if (v == 'pin' || v == 'mute' || v == 'clear') unawaited(_chatPref(chat, v));
      if (v == 'ttl') unawaited(_setDisappear(chat));
    },
    itemBuilder: (context) {
      Widget row(IconData icon, String text) =>
          ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon), title: Text(text));
      return [
        PopupMenuItem(value: 'search', child: row(AppIcons.search, inlineText(context, 'Search', 'جستجو'))),
        PopupMenuItem(
          value: 'pin',
          child: row(
            chat.pinned ? AppIcons.pinFilled : AppIcons.pin,
            chat.pinned ? context.l10n.unpinChat : context.l10n.pinChat,
          ),
        ),
        PopupMenuItem(
          value: 'mute',
          child: row(
            chat.muted ? AppIcons.bellRing : AppIcons.bellOff,
            chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat,
          ),
        ),
        PopupMenuItem(value: 'clear', child: row(AppIcons.trash2, context.l10n.clearChatHere)),
        if (chat.caps.setDisappear)
          PopupMenuItem(value: 'ttl', child: row(AppIcons.timer, context.l10n.disappearingMessages)),
        if (_agent != null) PopupMenuItem(value: 'ask', child: row(AppIcons.spark, context.l10n.askAnAgent)),
        if (_agent?.exchanges.isNotEmpty ?? false)
          PopupMenuItem(value: 'forget', child: row(AppIcons.brushCleaning, context.l10n.clearWhatIAskedAgentsHere)),
      ];
    },
  );
}

/// What was typed and not sent, per chat, until the app closes.
final Map<String, String> _drafts = {};

/// Which of the node's kinds each drawer tab (3 Docs, 4 Links, 5 GIFs, 6 Media, 7 Audio) lists.
const _mediaKinds = <int, List<String>>{
  3: ['files'],
  4: ['links'],
  5: ['gif'],
  6: ['media'],
  7: ['audio', 'voice'],
};

/// Where the composer stands in a chat that is only looked at: one button that joins it.
class _JoinBar extends StatelessWidget {
  const _JoinBar({required this.kind, required this.busy, required this.onJoin});
  final String kind;
  final bool busy;
  final VoidCallback onJoin;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: FilledButton(
      key: const ValueKey('join-found-chat'),
      onPressed: busy ? null : onJoin,
      style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(50)),
      child: busy
          ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
          : Text(
              kind == 'channel'
                  ? inlineText(context, 'Join channel', 'عضویت در کانال')
                  : inlineText(context, 'Join group', 'عضویت در گروه'),
            ),
    ),
  );
}

class _UnreadDivider extends StatelessWidget {
  const _UnreadDivider({required this.count});
  final int count;
  @override
  Widget build(BuildContext context) {
    final s = Theme.of(context).colorScheme;
    return Padding(
      key: const ValueKey('unread-divider'),
      padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.md)),
      child: Row(
        children: [
          Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.sm)),
            child: Text(
              count == 1 ? context.l10n.n1UnreadMessage : context.l10n.unreadMessages(count),
              style: TextStyle(color: s.primary, fontSize: context.text.small, fontWeight: context.weight(700)),
            ),
          ),
          Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
        ],
      ),
    );
  }
}

/// Why the person may not write in a chat, in words, from the reason code the network gave (see BridgedCaps.noSendWhy).
String noSendNotice(BuildContext context, String why) {
  final l = context.l10n;
  switch (why) {
    case 'readonly':
    case 'announce':
    case 'admins':
      return l.onlyAdminsCanPostHere;
    case 'moderators':
      return l.onlyModeratorsCanPostHere;
    case 'left':
      return l.joinToSendMessages;
    case 'deleted':
      return l.thisAccountWasDeleted;
    case 'system':
      return l.youCanTReplyToThis;
    default:
      return l.youCanTSendMessagesHere;
  }
}
