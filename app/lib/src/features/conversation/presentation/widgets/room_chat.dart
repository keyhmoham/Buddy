import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/active_timer.dart';
import '../../../../design/customization/props/chat_props.dart';
import '../../../../design/customization/props/layout_props.dart';
import '../../../../design/customization/props/shape_props.dart';
import '../../../../design/customization/props/text_props.dart';
import '../../../../design/theme/telegram_chat_style.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/tokens/design_palette.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/chat_parts.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/bot.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../../domain/models/reaction_choices.dart';
import '../../../../domain/models/room_message.dart';
import '../../../../domain/models/room_work.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../shared/agui/agui.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/rich_text/post_editor.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../../../shared/widgets/reaction_picker.dart';
import '../../../assistant/presentation/assistant.dart';
import '../../../assistant/presentation/project_folder_picker.dart';
import '../../../routines/presentation/routines_panel.dart';
import '../../../tools/presentation/connect/mcp_login_card.dart';
import '../../../voice/voice_model.dart';
import '../../../voice/voice_recorder.dart';
import '../../../voice/voice_recorder_bar.dart';
import '../room_chat_actions.dart';
import '../room_chat_scroll.dart';
import '../room_work_controller.dart';
import 'attachment_bubble.dart';
import 'body_framing.dart';
import 'forward_message_sheet.dart';
import 'link_preview_card.dart';
import 'message_edit_history.dart';
import 'room_chat_chrome.dart';
import 'room_chat_drafts.dart';
import 'room_chat_proxy_button.dart';
import 'room_chat_scroll.dart';
import 'room_chat_states.dart';
import 'room_chat_wallpaper.dart';
import 'room_chat_working.dart';
import 'room_threads.dart';
import 'room_work_view.dart';
import 'workspace_links.dart';

part 'room_chat/agent_work.dart';
part 'room_chat/attaching.dart';
part 'room_chat/bubble.dart';
part 'room_chat/composer.dart';
part 'room_chat/message_actions.dart';
part 'room_chat/message_list.dart';
part 'room_chat/people.dart';
part 'room_chat/scrolling.dart';
part 'room_chat/state.dart';
part 'room_chat/voice_message.dart';
part 'room_chat/writing.dart';

/// A room's conversation: the message list (chat bubbles, agent logs, files,
/// sandbox previews), the live "agent is working" status and the composer
/// (attachments, agent mentions, the message designer). Used by the workspace
/// for project rooms and by the messenger for every chat, direct ones included.
class RoomChat extends StatefulWidget {
  const RoomChat({
    super.key,
    required this.room,
    required this.messages,
    this.working = '',
    this.workingDetail = '',
    this.me = '',
    this.dependencies,
    this.spaceId = '',
    this.roomId = '',
    this.suggestions = false,
    this.mentionable = const [],
    this.onSend,
    this.flat = false,
    this.topContentInset = 0,
    this.bottomContentInset = 0,
    this.showListHeader = true,
    this.bare = false,
    this.leading,
    this.avatar,
    this.onAvatarTap,
    this.subtitle,
    this.hint = '',
    this.memberNames = const {},
    this.onEdit,
    this.onDelete,
    this.onReport,
    this.onTyping,
    this.typing = const [],
    this.receipts = false,
    this.plainAgents = false,
    this.twoPeople = false,
    this.peerSeenAt,
    this.composerNotice,
    this.composerBar,
    this.headerActions = const [],
    this.canModerate = false,
    this.hasMore = false,
    this.loading = false,
    this.loadError,
    this.onRetryLoad,
    this.loadingOlder = false,
    this.onLoadOlder,
    this.threadRoomId = '',
    this.threadTitle = '',
    this.onThread,
    this.direct = false,
    this.saved = false,
    this.peerId = '',
    this.chrome,
    this.actions,
    this.bodyBuilder,
    this.bodyFraming,
    this.linkPreviews = true,
    this.extraEntries = const [],
    this.attachExtras = const [],
    this.inputController,
    this.keyboardPanel,
    this.sendMenu = const [],
    this.onSendOption,
    this.botCommands = const [],
  });
  final String room;
  final List<RoomMessage> messages;
  final String working;
  final String workingDetail;
  final String me;
  final AppDependencies? dependencies;
  final String spaceId;
  final String roomId;

  /// Account id of the other side of a direct chat (not the Direct space room
  /// id). Required for `users.dm_file_upload` / voice notes.
  final String peerId;

  /// Shows the latest suggested task above the composer (the home chat).
  final bool suggestions;
  final List<Bot> mentionable;
  final Future<void> Function(
    String body,
    List<String> mentions,
    List<String> attachments, {
    String replyTo,
  })?
  onSend;
  final bool flat;
  final double topContentInset;

  /// Extra space under the message list and composer so a floating home tab
  /// bar can overlap the surface without covering content.
  final double bottomContentInset;

  /// When false, the in-list chat header is omitted (e.g. an outer avatar bar
  /// already provides title and actions).
  final bool showListHeader;

  /// Lays the header, messages and composer out without the floating panel
  /// frame, for a chat that fills its own page.
  final bool bare;

  /// Shown before the avatar in the header (e.g. a back button).
  final Widget? leading;

  /// Replaces the room's initial in the header.
  final Widget? avatar;

  /// Called with the message when the picture beside someone's messages is tapped (a profile opens from it).
  final void Function(RoomMessage message)? onAvatarTap;

  /// Replaces the message count under the title.
  final String? subtitle;
  /// What the empty message field says; who it is written to when empty.
  final String hint;

  /// Display names of members by account id, for senders the room's agents
  /// do not cover (e.g. the other person of a direct chat).
  final Map<String, String> memberNames;

  /// Change the text of one of the caller's messages; null hides "Edit".
  final Future<void> Function(RoomMessage message, String body)? onEdit;

  /// Delete a message for everyone; null hides "Delete".
  final Future<void> Function(RoomMessage message)? onDelete;

  /// Report someone else's message to the node's admins; null hides "Report".
  final Future<void> Function(RoomMessage message)? onReport;

  /// Called while the caller types (at most every few seconds).
  final VoidCallback? onTyping;

  /// Display names of the others typing now.
  final List<String> typing;

  /// Whether the caller's messages show sent / seen ticks (a direct chat
  /// with a person), and how far the other side has read (null: nothing yet).
  final bool receipts;

  /// A talk with one agent: what it writes lies on the page itself, without a
  /// bubble, a face or a name. In a room an agent has a bubble like anyone.
  final bool plainAgents;

  /// A talk between two people: faces and names would only repeat the header.
  final bool twoPeople;
  final DateTime? peerSeenAt;

  /// Shown instead of the composer when no one can write (a blocked chat).
  final String? composerNotice;

  /// Shown in place of [composerNotice]'s words (a Join button); has effect only with a notice set.
  final Widget? composerBar;

  /// Extra buttons at the end of the header (e.g. a chat's menu).
  final List<Widget> headerActions;

  /// Whether the caller may delete other people's messages.
  final bool canModerate;

  /// Whether older messages than [messages] still exist; scrolling to the top
  /// of the list asks [onLoadOlder] for the next page.
  final bool hasMore;

  /// Why the conversation could not be read (null: it was). Shown in place of the messages when there are none.
  final String? loadError;
  final VoidCallback? onRetryLoad;

  /// First page of the conversation is still loading; show message skeletons
  /// instead of the empty state when [messages] is empty.
  final bool loading;
  final bool loadingOlder;
  final VoidCallback? onLoadOlder;

  /// The room whose threads the header's thread switcher lists (its main
  /// thread's id); empty hides the switcher. [roomId] is then the thread
  /// shown, which is this room itself for its main thread.
  final String threadRoomId;

  /// The open thread's title; empty for the main thread.
  final String threadTitle;

  /// Switches the chat to another thread of the room.
  final void Function(RoomThread thread)? onThread;

  /// Direct (person-to-person) chat.
  final bool direct;

  /// Personal Buddy chat (self-chat).
  final bool saved;

  /// When the list header is hidden, the host reads these to keep Work and
  /// Routines on its own bar.
  final RoomChatChrome? chrome;

  /// What the chat does with a message (react, hide, keep, uploads, showing files). Null: the
  /// Decillion service does it, from [dependencies], as rooms and direct chats always have.
  final RoomChatActions? actions;

  /// Draws a message's content (files and text) in place of the screen's own, for a host whose
  /// messages carry more than text and files (a network's polls, previews and plugin cards).
  /// Return null to let the screen draw the message as usual.
  final Widget? Function(BuildContext context, RoomMessage message, Color foreground)?
  bodyBuilder;

  /// How [bodyBuilder]'s content sits in its bubble: text sharing its last line with the time, a lone picture without a
  /// bubble, a picture with words filling the bubble's top edge. Null: padded inside the bubble, as given.
  final BodyFraming Function(RoomMessage message)? bodyFraming;

  /// Things the host puts in the list between messages, in time order (a private agent answer).
  /// A card under a message that holds a web address. Off for a chat that lives on the device: its text is not sent to the node.
  final bool linkPreviews;
  final List<RoomChatEntry> extraEntries;

  /// More choices in the attach sheet (a poll, what a network's plugins add).
  final List<RoomChatAttachOption> attachExtras;

  /// The composer's text field controller, when the host wants to read or fill it (a draft kept
  /// per chat, an answer put in as a draft). Null: the screen keeps its own.
  final TextEditingController? inputController;

  /// A bot's keyboard (a messenger chat), shown like Telegram does: below the text field, in place of the phone's own
  /// keyboard, with a toggle button in the field's row. Its key decides when a new keyboard opens again.
  final Widget? keyboardPanel;

  /// More ways to send, offered on a long press of the Send button (silent, scheduled): icon, label, key. [onSendOption]
  /// answers whether to go on and send (it may ask something first, like a time); null or false keeps the text.
  final List<(IconData, String, String)> sendMenu;
  final Future<bool> Function(String key)? onSendOption;

  /// The commands of the bot this chat is with: typing "/" lists them (and, while there are any, the prompt commands are not
  /// offered, since a "/ask" would go to the bot). Tapping one sends it.
  final List<PromptCommand> botCommands;

  @override
  State<RoomChat> createState() => RoomChatState();
}

class RoomChatState extends _RoomChatBase
    with
        _RoomChatScrolling,
        _RoomChatAgentWork,
        _RoomChatWriting,
        _RoomChatAttaching,
        _RoomChatVoiceMessage,
        _RoomChatMessageActions,
        _RoomChatPeople,
        _RoomChatComposer,
        _RoomChatMessageList,
        _RoomChatBubble {
  /// Who does the chat's message actions: the host's, or the Decillion service.
  @override
  RoomChatActions? get _actions {
    final given = widget.actions;
    if (given != null) return given;
    final service = widget.dependencies?.service;
    if (service == null) return null;
    return ServiceChatActions(
      service,
      direct: widget.direct,
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      peerId: widget.peerId,
    );
  }

  @override
  void initState() {
    super.initState();
    _kbOpen = widget.keyboardPanel != null;
    _inputFocus.addListener(_inputFocused);
    _restore = RoomChatScrollStore.read(widget.spaceId, widget.roomId);
    if (_restore != null) _pinToBottom = _restore!.nearBottom;
    _chatScroll.addListener(_onScroll);
    _followWork();
  }

  @override
  void didUpdateWidget(covariant RoomChat oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.keyboardPanel == null) {
      _kbOpen = false;
    } else if (oldWidget.keyboardPanel?.key != widget.keyboardPanel?.key || oldWidget.roomId != widget.roomId) {
      // A new keyboard (or another chat's) opens by itself, as in Telegram.
      _kbOpen = true;
      _inputFocus.unfocus();
    }
    if (oldWidget.spaceId != widget.spaceId ||
        oldWidget.roomId != widget.roomId) {
      _persistScroll(oldWidget.spaceId, oldWidget.roomId);
      // A chat that went to a message stays there when its room becomes known.
      _restore = _revealed.isEmpty ? RoomChatScrollStore.read(widget.spaceId, widget.roomId) : null;
      _didRestore = false;
      _shiftForPrepend = false;
      _pinToBottom = _restore?.nearBottom ?? _revealed.isEmpty;
    }
    if (oldWidget.spaceId != widget.spaceId ||
        oldWidget.roomId != widget.roomId ||
        oldWidget.dependencies != widget.dependencies) {
      _followWork();
    }
    final oldOldest = _oldestId(oldWidget.messages);
    final newOldest = _oldestId(widget.messages);
    final prepended =
        oldOldest != null &&
        newOldest != null &&
        oldOldest != newOldest &&
        widget.messages.length > oldWidget.messages.length;
    if (prepended) {
      // Keep the viewport on the same messages when older ones are inserted
      // above. Applied in the layout that paints the new page, not after it.
      _shiftForPrepend = true;
    }
  }

  @override
  void dispose() {
    // Only write when we have a trustworthy position (restore finished or
    // there was nothing to restore). Leaving mid-restore keeps the prior save.
    if (_didRestore || _restore == null) _persistScroll();
    _work?.removeListener(_workChanged);
    _work?.dispose();
    _routinesTimer?.cancel();
    _routinesFirst?.cancel();
    unawaited(_voiceRecorder?.dispose() ?? Future<void>.value());
    if (widget.inputController == null) input.dispose();
    _inputFocus.dispose();
    _chatScroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final chrome = widget.chrome;
    if (chrome != null) {
      chrome.reveal = _reveal;
      final deps = widget.dependencies;
      final work = _work;
      chrome.openWork = work == null
          ? null
          : () => showRoomWork(
              context,
              work,
              onRunAgain: widget.onSend == null ? null : _runAgain,
              onHide: chrome.hideWork,
            );
      chrome.openRoutines = deps == null
          ? null
          : () => showRoutinesSheet(
              context,
              deps,
              widget.spaceId,
              widget.roomId,
              widget.room,
              onHide: chrome.hideRoutines,
            );
      final hasThreads = widget.threadRoomId.isNotEmpty &&
          widget.onThread != null &&
          deps != null;
      chrome.threadsLabel = widget.threadTitle.isEmpty
          ? context.l10n.threads
          : context.l10n.threadsIn(widget.threadTitle);
      chrome.openThreads = !hasThreads
          ? null
          : () async {
              final picked = await showRoomThreads(
                context,
                service: deps.service,
                spaceId: widget.spaceId,
                roomId: widget.threadRoomId,
                currentId: widget.roomId,
              );
              if (picked != null && mounted) widget.onThread?.call(picked);
            };
    }
    // Show the conversation chronologically (oldest→newest). message_list
    // returns newest-first, so sort by createdAt with the id as a tiebreaker.
    final messages = [..._visibleMessages]
      ..sort((a, b) {
        final c = a.createdAt.compareTo(b.createdAt);
        return c != 0 ? c : a.id.compareTo(b.id);
      });
    // Only the newest message's replies are offered: once the conversation
    // moves on, older ones no longer answer anything.
    _repliesFor = '';
    for (final m in messages.reversed) {
      if (m.kind == 'log') continue;
      if (m.senderIsAgent) _repliesFor = m.id;
      break;
    }
    final working = _workingIndicator();
    if (widget.flat) {
      // The list ends above the composer however tall it is (a bot's keyboard makes it taller).
      final bottomPad = (_composerH > 0
              ? _composerH + ChatMetrics.composerBottom + ChatMetrics.side
              : 84) + widget.bottomContentInset;
      WidgetsBinding.instance.addPostFrameCallback((_) => _measureComposer());
      return FloatingChatPanel(
        flat: true,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: _wall(context),
                child: messages.isEmpty &&
                        working == null &&
                        widget.typing.isEmpty &&
                        !widget.loading &&
                        !widget.loadingOlder &&
                        !widget.hasMore &&
                        !widget.showListHeader
                    // Nothing to scroll: centre the note in the free space
                    // between the floating bar and the composer.
                    ? Padding(
                        padding: EdgeInsets.fromLTRB(
                          context.space(12),
                          widget.topContentInset + ChatMetrics.gap,
                          context.space(12),
                          bottomPad - context.space(10),
                        ),
                        child: _emptyState(),
                      )
                    : _messageList(
                        padding: EdgeInsets.fromLTRB(
                          context.space(12),
                          widget.topContentInset + ChatMetrics.gap,
                          context.space(12),
                          bottomPad,
                        ),
                        children: _messageChildren(
                          context,
                          messages,
                          working,
                          withHeader: widget.showListHeader,
                        ),
                      ),
              ),
            ),
            Positioned(
              left: ChatMetrics.side,
              right: ChatMetrics.side,
              bottom: ChatMetrics.composerBottom + widget.bottomContentInset,
              child: NotificationListener<SizeChangedLayoutNotification>(
                onNotification: (_) {
                  WidgetsBinding.instance.addPostFrameCallback((_) => _measureComposer());
                  return false;
                },
                child: SizeChangedLayoutNotifier(key: _composerKey, child: _composer()),
              ),
            ),
          ],
        ),
      );
    }
    return FloatingChatPanel(
      flat: widget.flat || widget.bare,
      child: Column(
        children: [
          _chatHeader(),
          Expanded(
            child: CustomPaint(
              painter: _wall(context),
              child:
                  messages.isEmpty &&
                      widget.typing.isEmpty &&
                      working == null &&
                      !widget.loadingOlder &&
                      !widget.loading
                  ? _emptyState()
                  : messages.isEmpty && widget.loading
                  ? const SkeletonMessages()
                  : _messageList(
                      padding: context.insets(const EdgeInsets.all(12)),
                      children: _messageChildren(context, messages, working),
                    ),
            ),
          ),
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(12, 0, 12, 16)),
            child: _composer(),
          ),
        ],
      ),
    );
  }
}

// proxyPathIn extracts a gateway proxy path (/v1/proxy/{id}/) from a message
// body, if any.

// proxyTitle pulls a short title out of a proxy message (the "🔗 **Title**"
// lead), falling back to null.

// ProxyOpenButton opens the proxied sandbox page. On web the page is opened in
// a new browser tab (reliable); on native platforms it opens the in-app webview.

// WorkingIndicator shows, below the last message, which agent is working:
// a live sentence of what it is doing ("running in the sandbox…") or the
// answer it is writing as it comes, with how many requests wait after it.

// WorkingDots is the minimal animated part: three dots pulsing in sequence.

// logTitle derives a short label for an agentic-flow log message so it can be
// rendered as a collapsible section header.

// LogSection renders an agentic-flow log as a collapsible/expandable section
// between conversation messages.

