import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../shared/library_presence.dart';
import '../../../design/layout/feature_visibility.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_find.dart';
import '../../../domain/models/space.dart';
import '../../../data/repositories/agent_overlay_repository.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../workspace/presentation/workspace_screen.dart' show DirectChatLibrary;
import '../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../desk_host/presentation/chat_shell.dart';
import '../../conversation/presentation/widgets/body_framing.dart';
import '../../conversation/presentation/widgets/room_chat.dart';
import '../../tools/presentation/connect/add_app.dart';
import '../../tools/presentation/connect/mcp_connect_dialog.dart';
import 'agent_reply.dart';
import 'agent_widgets.dart';
import 'bridged_chat_view.dart';
import 'bridged_summary.dart';
import 'chat/attachments.dart';
import 'chat/bot_widgets.dart';
import 'chat/contact_picker.dart';
import 'chat/location_picker.dart';
import 'chat/message_ops.dart';
import 'chat/people_names.dart';
import 'chat/room_adapter.dart';
import 'groups/group_info_page.dart';
import 'mini_app/mini_app_page.dart';
import 'mini_app/telegram_links.dart';
import '../../../core/l10n/inline_text.dart';
import 'found/found_actions.dart';
import 'found/found_sheets.dart';
import 'found/messenger_links.dart';
import 'found/network_search.dart';
import 'profile/profile_page.dart';
import '../../../data/messenger_plugins/plugin_contract.dart';
import '../../../data/messenger_plugins/plugin_host.dart';
import 'chat_clear.dart';
import 'chat_media_list.dart';
import 'chat_search_screen.dart';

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
  late final BridgedChatActions _actions = BridgedChatActions(repo: widget.repo, api: widget.api, chatId: widget.chatId, onError: (e) => _snack(_errorText(e)), onForwarded: (t) => _snack(context.l10n.forwardedTo(t)), onThreadStarted: _openThread);
  /// A thread started under a message is a chat of its own: it opens next to this one.
  void _openThread(String id) {
    if (!mounted || widget.repo.chat(id) == null) return;
    unawaited(Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (_) => BridgedRoomPage(dependencies: widget.dependencies, repo: widget.repo, api: widget.api, chatId: id, agents: widget.agents, platformName: widget.platformName, plugins: widget.plugins, richHost: widget.richHost, deskBuilder: widget.deskBuilder, openUrl: widget.openUrl),
    )));
  }

  // How the next send goes (set from the Send button's long-press menu, used once).
  bool _silentNext = false, _viewOnceNext = false, _videoNoteNext = false;
  int _scheduleNext = 0;
  AgentChatController? _agent;
  List<Bot> _mentionable = const [];
  String _botsFor = '';
  late final int _unreadAtOpen;
  String _lastSeen = '';
  bool _prefetching = false;
  String _pressing = '';
  bool _joining = false;

  BridgedChat? get _chat => widget.repo.chat(widget.chatId);

  /// Set while the chat is only looked at, from a search, and can be joined.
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
        await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(
          builder: (_) => BridgedRoomPage(dependencies: widget.dependencies, repo: widget.repo, api: widget.api, chatId: id, agents: widget.agents, platformName: widget.platformName, plugins: widget.plugins, richHost: widget.richHost, deskBuilder: widget.deskBuilder, openUrl: widget.openUrl),
        ));
        return;
      }
    } catch (e) {
      _snack(_errorText(e));
    } finally {
      if (mounted) setState(() => _joining = false);
    }
  }

  BridgedPresence? _presence;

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

  /// The chat's agent thread and twin room, once the chat is known (it may not be in the list yet when the page opens).
  void _makeAgent() {
    final chat = _chat;
    final agents = widget.agents;
    // A chat that is only looked at gets no twin room and no agents until it is joined.
    if (_agent != null || agents == null || chat == null || _join != null) return;
    _agent = AgentChatController(agents, platform: chat.platform, chatId: chat.id)..addListener(_agentChanged);
    unawaited(_agent!.load());
  }

  /// Scrolls to a message a search found. One too far back to scroll to is shown by itself.
  Future<void> _goTo(BridgedMessage m) async {
    final there = await widget.repo.loadUntil(widget.chatId, m);
    if (!mounted) return;
    if (there) {
      // The rows that were just read are laid out with the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => _chrome.reveal?.call(m.id));
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    final note = inlineText(context, 'This message is too far back to scroll to, or was deleted since.', 'این پیام خیلی قدیمی‌تر از آن است که بتوان به آن رفت، یا پس از آن حذف شده است.');
    final chat = _chat;
    if (chat == null || (m.body.isEmpty && m.media == null)) return _snack(note);
    await showAppSheet<void>(
      context,
      FoundPostSheet(
        found: FoundAt(FindSource(platform: chat.platform, name: _platformName, offers: const []), Found(kind: FindKinds.messages, id: m.id, title: chat.title, avatar: chat.avatar, message: m)),
        api: widget.api,
        note: note,
        onLink: (_, u) {
          final link = Uri.tryParse(u);
          if (link != null) unawaited(_openUrl(link));
        },
      ),
    );
  }

  Future<void> _searchChat() async {
    final m = await Navigator.of(context).push<BridgedMessage>(MaterialPageRoute(builder: (_) => ChatSearchScreen(repo: widget.repo, api: widget.api, chatId: widget.chatId)));
    if (m != null && mounted) await _goTo(m);
  }

  /// Opens links to other chats and people of a messenger, as Explore does. Made with the first such link.
  NetworkSearch? _links;

  Future<bool> _openHere(Uri u) async {
    final api = widget.api;
    if (api is! MessengerFinder || messengerLinkOf(u) == null) return false;
    final links = _links ??= NetworkSearch(widget.repo, api as MessengerFinder);
    return FoundActions(widget.dependencies, links).openLink(context, u, login: _chat?.loginId ?? '');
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
      unawaited(_loadLibrary(a.spaceId));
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

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  String _errorText(Object e) => e is GatewayException ? e.message : '$e';

  /// What the person does with a button under a message or a key of a bot's keyboard.
  Future<void> _pressButton(BridgedMessage m, BridgedButton b) async {
    final chat = _chat;
    if (chat == null || _pressing.isNotEmpty) return;
    switch (b.kind) {
      case 'url':
        final u = Uri.tryParse(b.url);
        if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
          await _openUrl(u);
        } else {
          _snack(context.l10n.couldNotOpenThatLink);
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: b.url));
        _snack(context.l10n.copied);
      case 'text':
        try {
          await widget.repo.send(chat.id, b.text);
        } catch (e) {
          _snack(_errorText(e));
        }
      case 'callback' || 'webapp':
        setState(() => _pressing = b.id);
        try {
          final r = await widget.repo.pressButton(chat.id, m.id, b.id);
          await _showPressResult(r);
        } catch (e) {
          _snack(_errorText(e));
        } finally {
          if (mounted) setState(() => _pressing = '');
        }
      default:
        _snack(context.l10n.buttonNotAvailable);
    }
  }

  Future<void> _showPressResult(ButtonResult r) async {
    if (!mounted) return;
    final u = r.url.isEmpty ? null : Uri.tryParse(r.url);
    if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
      // A mini app opens inside the app, with Telegram's Web Apps bridge; a plain link in the browser.
      if (r.webApp) {
        await showMiniApp(context, title: _chat?.title ?? '', signedUrl: r.url, full: r.full, openExternal: _openUrl);
      } else {
        await _openUrl(u);
      }
    }
    if (r.text.isEmpty || !mounted) return;
    if (r.alert) {
      await showDialog<void>(context: context, builder: (c) => AlertDialog(content: Text(r.text), actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(context.l10n.close))]));
    } else {
      _snack(r.text);
    }
  }

  /// The Send button's long-press choices that this chat's network has.
  List<(IconData, String, String)> _sendMenu(BridgedChat chat) => [
        if (chat.caps.silent) (AppIcons.bellOff, context.l10n.sendSilently, 'silent'),
        if (chat.caps.schedule) (AppIcons.clockArrowUp, context.l10n.scheduleMessage, 'schedule'),
        if (chat.caps.viewOnce && _actions.pending.values.any((f) => f.mime.startsWith('image/') || f.mime.startsWith('video/'))) (AppIcons.filter, context.l10n.sendViewOnce, 'viewonce'),
        if (chat.caps.videoNote && _actions.pending.values.any((f) => f.mime.startsWith('video/'))) (AppIcons.circleDot, context.l10n.sendRoundVideo, 'videonote'),
      ];

  Future<bool> _sendOption(String key) async {
    switch (key) {
      case 'silent':
        _silentNext = true;
      case 'viewonce':
        _viewOnceNext = true;
      case 'videonote':
        _videoNoteNext = true;
      case 'schedule':
        final at = await askScheduleTime(context);
        if (at == null) return false;
        _scheduleNext = at.millisecondsSinceEpoch;
      default:
        return false;
    }
    return true;
  }

  Future<void> _sendLocation() async {
    final chat = _chat;
    if (chat == null) return;
    final p = await pickLocation(context, asLink: chat.caps.locationAs.isNotEmpty);
    if (p == null) return;
    try {
      await widget.repo.sendRich(chat.id, 'location', lat: p.lat, lng: p.lng, name: p.name, address: p.address);
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  Future<void> _sendContact() async {
    final chat = _chat;
    if (chat == null) return;
    final c = await pickContact(context, api: widget.api, platformId: chat.platform, platformName: _platformName, login: chat.loginId, how: chat.caps.contactAs);
    if (c == null) return;
    try {
      await widget.repo.sendRich(chat.id, 'contact', name: c.name, phone: c.phone);
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  Future<void> _setDisappear(BridgedChat chat) async {
    final s = await pickDisappear(context, chat.caps, chat.disappearAfter);
    if (s == null) return;
    try {
      await widget.repo.setDisappear(chat.id, s);
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  /// Opens the bot's menu app.
  Future<void> _openBotMenu(BridgedChat chat) async {
    try {
      await _showPressResult(await widget.repo.pressButton(chat.id, '', 'menu'));
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  Future<void> _openUrl(Uri u) async {
    // A link to a Telegram mini app opens it in the app, as Telegram does, and one to a chat or a person of a connected
    // messenger opens that; any other link, or one the network will not open, goes on to the browser.
    final chat = _chat;
    final app = chat != null && chat.platform == 'telegram' ? telegramMiniAppLink(u) : null;
    if (chat != null && app != null) {
      try {
        final r = await widget.repo.pressButton(chat.id, '', 'app:$app');
        if (r.webApp && r.url.isNotEmpty && mounted) {
          await showMiniApp(context, title: _miniAppTitle(u), signedUrl: r.url, openExternal: _openPlain);
          return;
        }
      } catch (_) {}
    }
    if (!mounted || await _openHere(u)) return;
    await _openPlain(u);
  }

  String _miniAppTitle(Uri u) => u.pathSegments.isEmpty ? '' : u.pathSegments.first;

  Future<void> _openPlain(Uri u) async {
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
    final silent = _silentNext, viewOnce = _viewOnceNext, videoNote = _videoNoteNext, at = _scheduleNext;
    _silentNext = _viewOnceNext = _videoNoteNext = false;
    _scheduleNext = 0;
    try {
      var reply = replyTo;
      var captioned = false;
      for (final f in files) {
        var w = 0, h = 0;
        if (f.mime.startsWith('image/')) (w, h) = await _imageSize(f.bytes!);
        final caption = files.length == 1 && chat.caps.caption && body.isNotEmpty;
        await widget.repo.sendMedia(chat.id, f.bytes!,
            name: f.name, mime: f.mime, caption: caption ? body : '', replyTo: reply, voice: f.voice, width: w, height: h, durationMs: f.durationMs, silent: silent, scheduleAt: at, viewOnce: viewOnce && f.mime.startsWith('image/') || viewOnce && f.mime.startsWith('video/'), videoNote: videoNote && f.mime.startsWith('video/'));
        captioned = captioned || caption;
        reply = '';
        _actions.pending.remove(f.id);
      }
      if (body.isNotEmpty && !captioned) await widget.repo.send(chat.id, body, replyTo: reply, silent: silent, scheduleAt: at);
      if (at > 0) _snack(context.l10n.scheduledFor(MaterialLocalizations.of(context).formatShortDate(DateTime.fromMillisecondsSinceEpoch(at)) + ' ' + TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(at)).format(context)));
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

  /// The profile of the chat, or of one person seen in it ([userId]); a group's page also manages the group.
  Future<void> _openProfile(BridgedChat chat, {String userId = ''}) async {
    final r = await openChatProfile(context, repo: widget.repo, api: widget.api, chatId: chat.id, userId: userId, onMessage: _openDirect);
    if (r == leftGroup && mounted) Navigator.of(context).pop();
  }

  /// Opens the direct chat made from a participant's profile.
  Future<void> _openDirect(String chatId) async {
    var chat = widget.repo.chat(chatId);
    final deps = widget.dependencies;
    if (chat == null) {
      // A chat with nothing in it yet is not in the network's list: it is read by itself.
      try {
        chat = await widget.api.chat(chatId);
      } on GatewayException catch (e) {
        _snack(e.message);
        return;
      }
      if (chat == null) return _snack(inlineText(context, 'The chat was made, but is not here yet. Try again in a moment.', 'گفتگو ساخته شد ولی هنوز نرسیده است. کمی بعد دوباره امتحان کنید.'));
      widget.repo.visit(Visit(chat));
    }
    if (!mounted) return;
    await Navigator.of(context).push<void>(MaterialPageRoute(
      builder: (_) => BridgedChatView(dependencies: deps, chat: summaryOfBridged(chat!, imageUrl: widget.api.mediaUrlNow(chat.avatar) ?? '')),
    ));
  }

  Future<void> _chatPref(BridgedChat chat, String what) async {
    try {
      if (what == 'pin') {
        await widget.repo.setChatPrefs(chat.id, pinned: !chat.pinned);
      } else if (what == 'mute') {
        await widget.repo.setChatPrefs(chat.id, muted: !chat.muted);
      } else if (what == 'clear') {
        final said = await clearBridgedChat(context, widget.repo, chat, _platformName);
        if (said != null) _snack(said);
      }
    } catch (e) {
      _snack(_errorText(e));
    }
  }

  // ── library (the same drawer a direct chat has) ───────────────────────────

  List<Bot> _apps = const [];
  List<Bot> _allBots = const [];
  Map<String, ({String auth, bool connected, String name})> _connections = const {};
  int _libraryTab = 1;
  final _shell = ChatShellController();

  Future<void> _loadLibrary(String spaceId) async {
    final service = widget.dependencies.service;
    try {
      final bots = await service.fetchSpaceBots(spaceId);
      var all = const <Bot>[];
      var connections = const <String, ({String auth, bool connected, String name})>{};
      try {
        all = await service.fetchBots();
      } catch (_) {}
      try {
        connections = await service.toolConnections(spaceId);
      } catch (_) {}
      if (!mounted) return;
      setState(() {
        _apps = [for (final b in bots) if (b.isTool && !b.isSandbox) b];
        _allBots = all;
        _connections = connections;
      });
    } catch (_) {}
  }

  Future<void> _reloadLibrary() async {
    final a = _agent;
    if (a == null || !a.hasDesk) return;
    await _loadMentionable(a.spaceId);
    await _loadLibrary(a.spaceId);
  }

  Future<void> _addLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await widget.dependencies.service.addBotToSpace(space, bot.id);
      if (bot.kind == 'tool' && mounted) {
        await connectMcpToolIfNeeded(context, widget.dependencies.service, botId: bot.id, spaceId: space, name: bot.name);
      }
      await _reloadLibrary();
    } catch (e) {
      _snack(context.l10n.couldNotAdd(e));
    }
  }

  Future<void> _removeLibraryBot(Bot bot) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    try {
      await widget.dependencies.service.removeBotFromSpace(space, bot.id);
      await _reloadLibrary();
    } catch (e) {
      _snack(context.l10n.couldNotRemove2(e));
    }
  }

  Future<void> _addLibraryApp() async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final added = await showAddApp(context, widget.dependencies.service, spaceId: space);
    if (added) await _reloadLibrary();
  }

  Future<void> _connectLibraryApp(Bot bot, bool reconnect) async {
    final space = _agent?.spaceId ?? '';
    if (space.isEmpty) return;
    final ok = await connectMcpTool(context, widget.dependencies.service, botId: bot.id, spaceId: space, name: bot.name, reconnect: reconnect);
    if (ok && mounted) await _reloadLibrary();
  }

  Widget _library(BridgedChat chat, {bool card = false}) {
    final a = _agent;
    return DirectChatLibrary(
      title: chat.title,
      tab: _libraryTab,
      // Switching tab only changes what the drawer lists; it must stay open.
      onTab: (t) => setState(() => _libraryTab = t),
      dependencies: widget.dependencies,
      spaceId: a?.spaceId ?? '',
      roomId: a?.roomId ?? '',
      agents: _mentionable,
      apps: _apps,
      allBots: _allBots,
      onAddBot: _addLibraryBot,
      onRemoveBot: _removeLibraryBot,
      onAddApp: _addLibraryApp,
      onOpenApp: (bot) {
        if (bot.isUnifiedTool) _shell.openApp(bot.id, bot.name);
      },
      appConnections: _connections,
      onConnectApp: _connectLibraryApp,
      card: card,
      probe: isLocalChat(chat.id)
          ? () => probeRoomLibrary(widget.dependencies.service, a?.spaceId ?? '', a?.roomId ?? '')
          : () => probeMessengerLibrary(widget.api, chat.id),
      // A messenger chat's media is read from its network, not from the Decillion room's files.
      mediaBuilder: isLocalChat(chat.id)
          ? null
          : (context, tab) => ChatMediaList(
              key: ValueKey('${chat.id}-$tab'),
              api: widget.api,
              chat: chat,
              kinds: _mediaKinds[tab] ?? const ['media'],
            ),
    );
  }

  /// Which of the node's kinds each drawer tab (3 Docs, 4 Links, 5 GIFs, 6 Media, 7 Audio) lists.
  static const _mediaKinds = <int, List<String>>{
    3: ['files'],
    4: ['links'],
    5: ['gif'],
    6: ['media'],
    7: ['audio', 'voice'],
  };

  // ── build ──────────────────────────────────────────────────────────────────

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
    final agent = _agent;
    final summary = summaryOfBridged(chat, imageUrl: widget.api.mediaUrlNow(chat.avatar) ?? '');
    return ChatShell(
      dependencies: widget.dependencies,
      controller: _shell,
      embedded: widget.embedded,
      chatOnly: _join != null,
      title: chat.title,
      subtitle: bridgedStatusLine(context, chat, _platformName, _presence),
      onTitleTap: isLocalChat(chat.id) ? null : () => unawaited(_openProfile(chat)),
      avatarBuilder: (size) => bridgedFace(chat, summary, size),
      spaceId: agent?.spaceId ?? '',
      roomId: agent?.roomId ?? '',
      actions: _join != null ? [
        // A chat that is only looked at has no menu.
        IconButton(key: const ValueKey('search-chat'), tooltip: inlineText(context, 'Search', 'جستجو'), visualDensity: VisualDensity.compact, onPressed: () => unawaited(_searchChat()), icon: const Icon(AppIcons.search)),
      ] : [
        if (_chrome.showWork) IconButton(tooltip: context.l10n.work, visualDensity: VisualDensity.compact, onPressed: () => _chrome.openWork?.call(), icon: const Icon(AppIcons.history)),
        if (_chrome.showRoutines) IconButton(tooltip: context.l10n.routines, visualDensity: VisualDensity.compact, onPressed: () => _chrome.openRoutines?.call(), icon: const Icon(AppIcons.clock)),
      ],
      menu: _join != null ? null : _menu(chat),
      library: (context, {bool card = false}) => _library(chat, card: card),
      chat: (context, topInset) => RoomChat(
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
        onAvatarTap: isLocalChat(chat.id)
            ? null
            : (m) {
                final who = byId[m.id]?.sender;
                if (who != null && !who.me && who.id.isNotEmpty) unawaited(_openProfile(chat, userId: chat.kind == 'dm' ? '' : who.id));
              },
        onTyping: () => unawaited(repo.typing(chat.id, on: true)),
        typing: typingNames(repo.typingIn(chat.id), chat, context.l10n.someone),
        composerBar: _join == null ? null : _JoinBar(kind: chat.kind, busy: _joining, onJoin: () => unawaited(_joinChat())),
        composerNotice: _join != null ? context.l10n.joinToSendMessages : chat.blocked ? context.l10n.youBlockedThisChat : (chat.caps.noSend ? noSendNotice(context, chat.caps.noSendWhy) : (chat.request ? context.l10n.thisIsAMessageRequestNothing : null)),
        chrome: _chrome,
        inputController: _input,
        bare: true,
        flat: true,
        showListHeader: false,
        topContentInset: topInset,
        twoPeople: chat.kind == 'dm',
        hint: chat.kind == 'dm' ? inlineText(context, 'Message', 'پیام') : inlineText(context, 'Message ${chat.title}', 'پیام به ${chat.title}'),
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
            RoomChatAttachOption(icon: AppIcons.layoutGrid, label: widget.repo.botOf(chat.id)!.menuText.isEmpty ? context.l10n.botMenu : widget.repo.botOf(chat.id)!.menuText, onTap: () => unawaited(_openBotMenu(chat))),
          if (chat.caps.location) RoomChatAttachOption(icon: AppIcons.mapPin, label: context.l10n.sendLocation, onTap: () => unawaited(_sendLocation())),
          if (chat.caps.contact) RoomChatAttachOption(icon: AppIcons.person, label: context.l10n.sendContact, onTap: () => unawaited(_sendContact())),
          if (chat.caps.poll) RoomChatAttachOption(icon: AppIcons.chartBar, label: context.l10n.poll, onTap: () => unawaited(_newPoll())),
          for (final e in _entries) RoomChatAttachOption(icon: AppIcons.puzzle, label: e.label, onTap: () => unawaited(_run(e.action, null))),
        ],
        linkPreviews: !isLocalChat(chat.id),
        botCommands: chat.caps.botCommands ? botPromptCommands(widget.repo.botOf(chat.id)) : const [],
        keyboardPanel: _keyboardBar(chat),
        sendMenu: _sendMenu(chat),
        onSendOption: _sendOption,
        bodyBuilder: (context, m, fg) {
          final b = byId[m.id];
          if (b == null) return null;
          return bridgedBody(context, b, fg, api: widget.api, slots: widget.plugins?.peek(b, chat), onOpenLink: (u) => unawaited(_openUrl(u)), onPluginEvent: (h, d) => unawaited(_onPlugin(b, h, d)), onButton: chat.caps.buttons ? (btn) => unawaited(_pressButton(b, btn)) : null, pressing: _pressing, framing: framingOf(b, slots: widget.plugins?.peek(b, chat)));
        },
        bodyFraming: (m) {
          final b = byId[m.id];
          return b == null ? BodyFraming.none : framingOf(b, slots: widget.plugins?.peek(b, chat));
        },
      ),
    );
  }

  Widget? _keyboardBar(BridgedChat chat) {
    if (!chat.caps.replyKeyboard) return null;
    final k = widget.repo.keyboardOf(chat.id);
    if (k == null) return null;
    // A key of the keyboard answers the message that set it.
    BridgedMessage? owner;
    for (final m in widget.repo.messagesOf(chat.id).reversed) {
      if (m.keyboard != null) {
        owner = m;
        break;
      }
    }
    final from = owner;
    if (from == null) return null;
    return BotKeyboardPanel(
      // A keyboard set by another message opens again by itself.
      key: ValueKey('kb-${chat.id}-${from.id}'),
      keyboard: k,
      onKey: (b) => unawaited(_pressButton(from, b)),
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
          Widget row(IconData icon, String text) => ListTile(contentPadding: EdgeInsets.zero, leading: Icon(icon), title: Text(text));
          return [
            PopupMenuItem(value: 'search', child: row(AppIcons.search, inlineText(context, 'Search', 'جستجو'))),
            PopupMenuItem(value: 'pin', child: row(chat.pinned ? AppIcons.pinFilled : AppIcons.pin, chat.pinned ? context.l10n.unpinChat : context.l10n.pinChat)),
            PopupMenuItem(value: 'mute', child: row(chat.muted ? AppIcons.bellRing : AppIcons.bellOff, chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat)),
            PopupMenuItem(value: 'clear', child: row(AppIcons.trash2, context.l10n.clearChatHere)),
            if (chat.caps.setDisappear) PopupMenuItem(value: 'ttl', child: row(AppIcons.timer, context.l10n.disappearingMessages)),
            if (_agent != null) PopupMenuItem(value: 'ask', child: row(AppIcons.spark, context.l10n.askAnAgent)),
            if (_agent?.exchanges.isNotEmpty ?? false) PopupMenuItem(value: 'forget', child: row(AppIcons.brushCleaning, context.l10n.clearWhatIAskedAgentsHere)),
          ];
        },
      );
}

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
              : Text(kind == 'channel' ? inlineText(context, 'Join channel', 'عضویت در کانال') : inlineText(context, 'Join group', 'عضویت در گروه')),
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
      padding: const EdgeInsets.symmetric(vertical: AppSpacing.xs, horizontal: AppSpacing.md),
      child: Row(children: [
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
        Padding(padding: const EdgeInsets.symmetric(horizontal: AppSpacing.sm), child: Text(count == 1 ? context.l10n.n1UnreadMessage : context.l10n.unreadMessages(count), style: TextStyle(color: s.primary, fontSize: AppText.small, fontWeight: FontWeight.w700))),
        Expanded(child: Divider(color: s.primary.withValues(alpha: .5))),
      ]),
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
