import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_text.dart';
import '../../../../design/tokens/design_palette.dart';
import '../../../../design/widgets/chat_parts.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/glass_surface.dart';
import '../../../../core/l10n/inline_text.dart';
import 'link_preview_card.dart';
import 'dart:async';
import 'dart:math' as math;

import 'package:file_selector/file_selector.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show DateFormat;

import '../../../../shared/agui/agui.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/active_timer.dart';
import '../../../../design/layout/feature_visibility.dart';
import '../../../../design/tokens/app_colors.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/theme/telegram_chat_style.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/theme_roles.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../domain/models/bot.dart';
import '../../../../domain/models/space.dart';
import '../../../../domain/models/uploaded_file.dart';
import '../../../../data/services/buddy_service.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../../../design/widgets/mini_tag.dart';
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../assistant/presentation/assistant.dart';
import '../../../routines/presentation/routines_panel.dart';
import '../../../../shared/rich_text/post_editor.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../tools/presentation/connect/mcp_login_card.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../voice/voice_model.dart';
import '../../../voice/voice_recorder.dart';
import '../../../voice/voice_recorder_bar.dart';
import '../../../../domain/models/room_work.dart';
import '../room_chat_actions.dart';
import '../room_chat_scroll.dart';
import '../room_work_controller.dart';
import 'attachment_bubble.dart';
import 'body_framing.dart';
import 'forward_message_sheet.dart';
import 'message_edit_history.dart';
import 'room_threads.dart';
import 'room_work_view.dart';
import 'workspace_links.dart';
import '../../../../domain/models/reaction_choices.dart';
import '../../../../shared/widgets/reaction_picker.dart';
import '../../../../shared/navigation/app_routes.dart';

/// Lets a host header open the same work and routines panels as the room
/// header. [RoomChat] fills the callbacks while it builds.
/// One thing a host adds to the message list, placed by its time.
class RoomChatEntry {
  const RoomChatEntry({required this.at, required this.child, this.id = ''});
  final DateTime at;
  final Widget child;
  final String id;
}

/// One more entry of the attach sheet.
class RoomChatAttachOption {
  const RoomChatAttachOption({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

}

class RoomChatChrome extends ChangeNotifier {
  /// Scrolls to a message the chat holds and marks it for a moment. Null while no chat is drawn.
  void Function(String messageId)? reveal;

  VoidCallback? openWork;
  VoidCallback? openRoutines;

  /// The room this chrome belongs to (`space/room`), for what a person put away.
  String roomKey = '';
  bool _hasWork = false;
  int _workStamp = 0, _routineCount = 0;

  /// Agents work in this room now, or did (there is a run to look at), and the person has not put the entry away. A
  /// host that shows its Work entry only when something is there reads this and listens for it to change (and for
  /// [FeatureVisibility.listenable]).
  bool get showWork => _hasWork && !FeatureVisibility.hidden(FeatureVisibility.work, roomKey, _workStamp);

  /// The room has at least one routine, and the person has not put the entry away.
  bool get showRoutines =>
      _routineCount > 0 && !FeatureVisibility.hidden(FeatureVisibility.routines, roomKey, _routineCount);

  /// Puts the entries away until the room's work or routines change.
  void hideWork() => FeatureVisibility.hide(FeatureVisibility.work, roomKey, _workStamp);
  void hideRoutines() => FeatureVisibility.hide(FeatureVisibility.routines, roomKey, _routineCount);

  /// Records what the room has. [quiet] stays silent for a change made while the host builds.
  void setPresence({bool? work, int? workStamp, int? routines, bool quiet = false}) {
    final changed = (work != null && work != _hasWork) ||
        (workStamp != null && workStamp != _workStamp) ||
        (routines != null && routines != _routineCount);
    _hasWork = work ?? _hasWork;
    _workStamp = workStamp ?? _workStamp;
    _routineCount = routines ?? _routineCount;
    if (changed && !quiet) notifyListeners();
  }

  /// Opens the room's thread list (null when the room has none) and the
  /// label of that menu row.
  VoidCallback? openThreads;
  String threadsLabel = '';
}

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
  State<RoomChat> createState() => _RoomChatState();
}

/// Scroll position that places loaded messages before the first paint.
///
/// The default list starts at offset 0 and then animates toward the latest
/// message once the extent is known. This corrects the offset during layout
/// instead, so the thread is already where it belongs when it appears.
/// Marks the message a search led to: a tint that fades.
class _Flash extends StatelessWidget {
  const _Flash({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<double>(
    tween: Tween(begin: .28, end: 0),
    duration: const Duration(milliseconds: 2200),
    curve: Curves.easeInCubic,
    child: child,
    builder: (context, a, child) => DecoratedBox(
      decoration: BoxDecoration(
        color: Theme.of(context).colorScheme.primary.withValues(alpha: a),
        borderRadius: BorderRadius.circular(16),
      ),
      child: child,
    ),
  );
}

class _ChatScrollController extends ScrollController {
  _ChatScrollController(this.host);

  final _RoomChatState host;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) {
    return _ChatScrollPosition(
      physics: physics,
      context: context,
      oldPosition: oldPosition,
      host: host,
    );
  }
}

class _ChatScrollPosition extends ScrollPositionWithSingleContext {
  _ChatScrollPosition({
    required super.physics,
    required super.context,
    required this.host,
    super.oldPosition,
  }) : super(initialPixels: 0);

  final _RoomChatState host;

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    final oldPixels = hasPixels ? pixels : 0.0;
    final firstLayout = !hasContentDimensions;
    final oldMax = hasContentDimensions
        ? this.maxScrollExtent
        : maxScrollExtent;
    final accepted = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    final target = host.instantOffset(
      oldPixels: oldPixels,
      oldMax: oldMax,
      minExtent: minScrollExtent,
      maxExtent: maxScrollExtent,
      userDragging: activity is DragScrollActivity,
      firstLayout: firstLayout,
    );
    if (target == null) return accepted;
    final next = target.clamp(minScrollExtent, maxScrollExtent);
    if ((pixels - next).abs() <= 0.5) return accepted;
    if (activity is! IdleScrollActivity && activity is! DragScrollActivity) {
      goIdle();
    }
    correctPixels(next);
    host.noteInstantCorrection();
    return false;
  }
}

class _RoomChatState extends State<RoomChat> {
  /// Room message ids the caller hid this session (until the parent reloads).
  final Set<String> _hiddenHere = {};

  /// Optimistic reaction emoji by message id (until the next list refresh).
  final Map<String, String> _myReaction = {};

  /// The message whose reply chips are offered (the newest, from an agent).
  String _repliesFor = '';

  late final TextEditingController input =
      widget.inputController ?? TextEditingController();
  final Set<String> _mentions = {};
  final Map<String, String> _mentionNames = {};
  final List<_DraftAttachment> _drafts = [];
  late final _ChatScrollController _chatScroll = _ChatScrollController(this);
  final Set<String> _expandedLogs = {};

  /// The message last scrolled to ([_reveal]), and how often one was.
  String _revealed = '';
  int _reveals = 0;
  final GlobalKey _revealedKey = GlobalKey();
  bool _sending = false;

  /// In-app voice note: recording or stopped-to-preview (Decillion composer).
  VoiceMessageRecorder? _voiceRecorder;
  String? _voicePhase; // 'recording' | 'stopped'
  VoiceNote? _voiceFile;
  DateTime _voiceStartedAt = DateTime.now();

  /// Scroll to restore after this chat was left and opened again; null when
  /// the person has not scrolled this room yet (land on the live bottom).
  RoomChatScroll? _restore;

  /// True once [_restore] has been applied (or there was nothing to restore).
  bool _didRestore = false;

  /// Older messages were inserted above the viewport. The next layout keeps
  /// the same messages on screen by shifting the offset with the extent.
  bool _shiftForPrepend = false;

  /// A post-frame announcement of a silent layout correction is already queued.
  bool _announceScheduled = false;

  /// Whether the list is following the live end. Kept across remounts when
  /// the saved scroll was near the bottom, so new messages still stick.
  bool _pinToBottom = true;

  /// Lays out the whole thread in one pass so the scroll extent is exact
  /// before the first paint. A lazy estimate would place the list, then
  /// glide as the real height arrives.
  static const _messageCacheExtent = 10000000.0;

  /// Who does the chat's message actions: the host's, or the Decillion service.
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

  /// The room's agent work (runs, live drafts, questions), when the chat
  /// knows its project and room.
  RoomWorkController? _work;

  /// The message the next one answers, and the message being changed.
  RoomMessage? _replyTo;
  RoomMessage? _editing;
  DateTime _typedAt = DateTime.fromMillisecondsSinceEpoch(0);

  void _typed(String _) {
    // The send button turns into Stop on an empty composer, and a leading /
    // offers the prompt commands.
    setState(() {});
    final now = DateTime.now();
    if (widget.onTyping == null ||
        _editing != null ||
        now.difference(_typedAt) < const Duration(seconds: 4)) {
      return;
    }
    _typedAt = now;
    widget.onTyping!();
  }

  final FocusNode _inputFocus = FocusNode();
  final GlobalKey _composerKey = GlobalKey();
  bool _kbOpen = false;
  double _composerH = 0;

  void _inputFocused() {
    // Tapping the text field brings up the phone's keyboard: the bot's one steps aside.
    if (_inputFocus.hasFocus && _kbOpen) setState(() => _kbOpen = false);
  }

  void _toggleBotKeyboard() {
    if (_kbOpen) {
      setState(() => _kbOpen = false);
      _inputFocus.requestFocus();
    } else {
      _inputFocus.unfocus();
      setState(() => _kbOpen = true);
    }
  }

  void _measureComposer() {
    final h = _composerKey.currentContext?.size?.height;
    if (h != null && (h - _composerH).abs() > 0.5 && mounted) setState(() => _composerH = h);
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

  /// Persists the current offset so a later visit to this room restores it.
  void _persistScroll([String? spaceId, String? roomId]) {
    if (!_chatScroll.hasClients) return;
    // Do not overwrite a saved session with a half-restored / unloaded list.
    if (!_didRestore && _restore != null) return;
    final pos = _chatScroll.position;
    final nearBottom = pos.maxScrollExtent - pos.pixels < 160;
    _pinToBottom = nearBottom;
    RoomChatScrollStore.save(
      spaceId ?? widget.spaceId,
      roomId ?? widget.roomId,
      RoomChatScroll(
        offset: pos.pixels,
        nearBottom: nearBottom,
        maxExtent: pos.maxScrollExtent,
      ),
    );
  }

  void _onScroll() {
    if (!_chatScroll.hasClients) return;
    _persistScroll();
    if (widget.onLoadOlder == null || !widget.hasMore || widget.loadingOlder) {
      return;
    }
    // Near the top of an oldest→newest list: ask for the previous page.
    if (_chatScroll.position.pixels <= 80) widget.onLoadOlder!();
  }

  void _reveal(String id) {
    if (!mounted) return;
    setState(() {
      _revealed = id;
      _reveals++;
      _pinToBottom = false;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final row = _revealedKey.currentContext;
      if (row != null) unawaited(Scrollable.ensureVisible(row, alignment: .35));
    });
  }

  /// Offset to apply during layout, before paint, so messages appear where
  /// they belong. Null leaves the current offset alone.
  ///
  /// [jumpTo] runs after the frame and starts a ballistic activity, which
  /// shows the thread scrolling into place as it loads. Correcting here is
  /// the first paint.
  double? instantOffset({
    required double oldPixels,
    required double oldMax,
    required double minExtent,
    required double maxExtent,
    required bool userDragging,
    bool firstLayout = false,
  }) {
    if (_shiftForPrepend && !userDragging) {
      _shiftForPrepend = false;
      return (oldPixels + (maxExtent - oldMax)).clamp(minExtent, maxExtent);
    }
    final saved = _restore;
    if (!_didRestore && saved != null && widget.messages.isNotEmpty) {
      _didRestore = true;
      _pinToBottom = saved.nearBottom;
      _shiftForPrepend = false;
      if (saved.nearBottom) return maxExtent;
      return saved.offsetFor(maxExtent).clamp(minExtent, maxExtent);
    }
    // Follow the live end only while the list is actually resting there (or
    // on its first layout). "Near the bottom" is not enough: a wheel or
    // trackpad step is not a drag, so snapping back from a small scroll up
    // would undo it on the next layout and the list would feel stuck.
    final atBottom = firstLayout || oldPixels >= oldMax - 0.5;
    if (_pinToBottom && !userDragging && atBottom) return maxExtent;
    if (!userDragging && (oldPixels < minExtent || oldPixels > maxExtent)) {
      return oldPixels.clamp(minExtent, maxExtent);
    }
    return null;
  }

  /// Tells listeners the list is already at [instantOffset]'s target. The
  /// correction itself does not notify, so a collapsing header still learns
  /// the real offset without a scroll animation.
  void noteInstantCorrection() {
    if (_announceScheduled) return;
    _announceScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _announceScheduled = false;
      if (!mounted || !_chatScroll.hasClients) return;
      _persistScroll();
      final pixels = _chatScroll.position.pixels;
      if (widget.onLoadOlder != null &&
          widget.hasMore &&
          !widget.loadingOlder &&
          pixels <= 80) {
        widget.onLoadOlder!();
      }
      final context = _chatScroll.position.context.notificationContext;
      if (context == null || !context.mounted) return;
      ScrollUpdateNotification(
        metrics: _chatScroll.position.copyWith(),
        context: context,
        scrollDelta: 0,
      ).dispatch(context);
    });
  }

  /// The id of the chronologically oldest message, for detecting prepends.
  static String? _oldestId(List<RoomMessage> messages) {
    if (messages.isEmpty) return null;
    var oldest = messages.first;
    for (final m in messages) {
      final c = m.createdAt.compareTo(oldest.createdAt);
      if (c < 0 || (c == 0 && m.id.compareTo(oldest.id) < 0)) oldest = m;
    }
    return oldest.id;
  }

  /// Whether each room was last seen to have routines, so a chat opened again starts with its menu right.
  static final Map<String, int> _routinesSeen = {};
  Timer? _routinesTimer, _routinesFirst;
  bool _wasBusy = false;

  String get _roomKey => '${widget.spaceId}/${widget.roomId}';

  /// Keeps the host's Routines entry in step with the room: asked once shortly after the chat opens (never before
  /// the messages), then now and then, and again whenever the agents finish something (they may have made one).
  void _followRoutines() {
    _routinesTimer?.cancel();
    _routinesTimer = null;
    _routinesFirst?.cancel();
    _routinesFirst = null;
    final chrome = widget.chrome;
    final service = widget.dependencies?.service;
    if (chrome == null || service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) return;
    chrome.roomKey = _roomKey;
    chrome.setPresence(routines: _routinesSeen[_roomKey] ?? 0, quiet: true);
    _routinesFirst = Timer(const Duration(seconds: 2), () {
      if (mounted) unawaited(_checkRoutines());
    });
    _routinesTimer = ActiveTimer.periodic(const Duration(seconds: 60), (_) => unawaited(_checkRoutines()));
  }

  Future<void> _checkRoutines() async {
    final chrome = widget.chrome;
    final service = widget.dependencies?.service;
    if (chrome == null || service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) return;
    final key = _roomKey;
    try {
      final list = await service.fetchRoutines(widget.spaceId, roomId: widget.roomId);
      _routinesSeen[key] = list.length;
      if (mounted && key == _roomKey) chrome.setPresence(routines: list.length);
    } catch (_) {
      // Keeps what it knew: a failed read must not make the entry vanish.
    }
  }

  void _followWork() {
    _work?.removeListener(_workChanged);
    _work?.dispose();
    _work = null;
    _wasBusy = false;
    widget.chrome?.setPresence(work: false, workStamp: 0, quiet: true);
    final service = widget.dependencies?.service;
    _followRoutines();
    if (service == null || widget.spaceId.isEmpty || widget.roomId.isEmpty) {
      return;
    }
    _work =
        RoomWorkController(
            service,
            spaceId: widget.spaceId,
            roomId: widget.roomId,
          )
          ..addListener(_workChanged)
          ..start();
  }

  void _workChanged() {
    if (!mounted) return;
    final w = _work;
    if (w != null) {
      widget.chrome?.setPresence(
        work: w.busy || w.history.isNotEmpty || w.failure != null || w.interrupted != null,
        workStamp: w.history.length * 2 + (w.busy ? 1 : 0),
      );
      // An agent that just finished may have set a routine up.
      if (_wasBusy && !w.busy) unawaited(_checkRoutines());
      _wasBusy = w.busy;
    }
    setState(() {});
  }

  /// Agents are on it in this room.
  bool get _busy => _work?.busy ?? false;

  Future<void> _stopWork() async {
    final work = _work;
    if (work == null) return;
    final error = await work.stopAll();
    if (error != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.someWorkCouldNotBeStopped,
          ),
        ),
      );
    }
  }

  Future<void> _answer(AgentQuestion q, String answer) async {
    try {
      await _work?.answer(q, answer);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotAnswer(e))));
      }
    }
  }

  /// Sends a failed run's prompt to its agent again.
  Future<void> _runAgain(WorkEntry failed) async {
    _work?.dismiss(failed.runId);
    try {
      await widget.onSend?.call(failed.prompt, [
        failed.botId,
      ], const <String>[]);
    } catch (_) {
      // The parent reports the error.
    }
  }

  void _pickCommand(PromptCommand c) {
    if (widget.botCommands.contains(c)) {
      // A bot's command goes at once, like a tap on a suggestion in a messenger.
      unawaited(_submit(c.command));
      return;
    }
    final text = '${c.command} ';
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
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

  void _toggleLog(String id) {
    setState(() {
      if (!_expandedLogs.remove(id)) _expandedLogs.add(id);
    });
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

  void _pickMention([BuildContext? anchor]) {
    final agents = widget.mentionable;
    if (agents.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.noAgentsInThisWorkspaceTo),
        ),
      );
      return;
    }
    showAppPicker<Bot>(
      context: context,
      anchor: anchor,
      showDragHandle: false,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 360,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(16),
                child: Text(
                  context.l10n.mentionAnAgent,
                  style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: agents.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final b = agents[i];
                    final already = _mentions.contains(b.id);
                    return ListTile(
                      leading: BotAvatar(bot: b, radius: 14),
                      title: Text(b.name, style: const TextStyle(fontSize: AppText.label)),
                      subtitle: Text(
                        b.kind,
                        style: const TextStyle(fontSize: AppText.small),
                      ),
                      trailing: Icon(
                        already
                            ? AppIcons.circleCheck
                            : AppIcons.circlePlus,
                      ),
                      onTap: () => Navigator.pop(context, b),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((b) {
      if (b == null || !mounted) return;
      setState(() {
        _mentions.add(b.id);
        _mentionNames[b.id] = b.name;
        if (!input.text.endsWith(' ')) input.text += ' ';
        input.text += '@${b.name} ';
      });
    });
  }

  void _removeMention(String id) {
    setState(() => _mentions.remove(id));
  }

  // Opens the markup message designer (like the post designer) so the user can
  // author a rich message and send it to the room chat.
  Future<void> _openDesigner() async {
    final initial = input.text.trim().isEmpty ? null : input.text.trim();
    final md = await showMessageDesigner(context, initial: initial);
    if (md == null || md.trim().isEmpty || !mounted) return;
    final attachments = _drafts
        .where((d) => d.uploaded && d.fileId.isNotEmpty)
        .map((d) => d.fileId)
        .toList();
    input.text = md;
    try {
      await widget.onSend?.call(
        md,
        _mentions.toList(),
        attachments,
        replyTo: _replyTo?.id ?? '',
      );
    } catch (_) {
      // The parent reports the error. Keep the designed message and files.
      return;
    }
    if (!mounted) return;
    input.clear();
    setState(() {
      _mentions.clear();
      _replyTo = null;
      for (final d in _drafts.toList()) {
        _drafts.remove(d);
      }
    });
  }

  Future<void> _sendOptions() async {
    final key = await showAppPicker<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (icon, label, value) in widget.sendMenu) ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, value)),
          const SizedBox(height: 8),
        ]),
      ),
    );
    if (key == null || !mounted) return;
    final go = await widget.onSendOption?.call(key) ?? false;
    if (go && mounted) await _submit(input.text);
  }

  Future<void> _submit(String value) async {
    final editing = _editing;
    if (editing != null) {
      final body = value.trim();
      if (body.isEmpty || _sending) return;
      setState(() => _sending = true);
      try {
        if (body != editing.body.trim()) {
          await widget.onEdit?.call(editing, body);
        }
        if (!mounted) return;
        input.clear();
        setState(() => _editing = null);
      } catch (_) {
        // The parent reports the error; keep the text to retry.
      } finally {
        if (mounted) setState(() => _sending = false);
      }
      return;
    }
    final drafts = _drafts
        .where((d) => d.uploaded && d.fileId.isNotEmpty)
        .toList();
    final attachments = drafts.map((d) => d.fileId).toList();
    if (value.trim().isEmpty && attachments.isEmpty) return;
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await widget.onSend?.call(
        value.trim(),
        _mentions.toList(),
        attachments,
        replyTo: _replyTo?.id ?? '',
      );
      if (!mounted) return;
      // Success: drop the sent attachments and clear the composer.
      for (final d in _drafts.toList()) {
        _drafts.remove(d);
      }
      input.clear();
      setState(() {
        _mentions.clear();
        _replyTo = null;
      });
    } catch (_) {
      // Keep the composer + drafts so the user can retry.
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  // ── message actions ─────────────────────────────────────────────────────

  RoomMessage? _byId(String id) {
    for (final m in widget.messages) {
      if (m.id == id) return m;
    }
    return null;
  }


  Future<void> _messageMenu(
    RoomMessage m, {
    Offset? at,
    BuildContext? anchor,
  }) async {
    if (m.id.isEmpty || m.kind == 'log') return;
    final mine = _isMine(m);
    final canWrite = widget.onSend != null && widget.composerNotice == null;
    final actionsApi = _actions;
    final canSocial = actionsApi != null && m.id.isNotEmpty;
    final actions = <(IconData, String, String)>[
      if (canWrite && (actionsApi?.canReplyTo(m) ?? true))
        (AppIcons.reply, appL10n.data('Reply'), 'reply'),
      if (canSocial && actionsApi.canReact)
        (AppIcons.smilePlus, appL10n.data('React'), 'react'),
      if (widget.dependencies != null &&
          (actionsApi?.canForwardMessage(m) ?? true) &&
          (m.body.trim().isNotEmpty || m.attachments.isNotEmpty))
        (AppIcons.forwardTo, appL10n.data('Forward'), 'forward'),
      if (m.body.trim().isNotEmpty) (AppIcons.copy, appL10n.data('Copy text'), 'copy'),
      if (mine &&
          widget.onEdit != null &&
          canWrite &&
          (actionsApi?.canEdit(m) ?? true) &&
          m.body.trim().isNotEmpty)
        (AppIcons.pencil, appL10n.data('Edit'), 'edit'),
      if (m.edited &&
          widget.dependencies != null &&
          (actionsApi?.canViewEditHistory ?? true))
        (AppIcons.history, appL10n.data('Edit history'), 'history'),
      if (canSocial &&
          actionsApi.canKeep &&
          !mine &&
          m.attachments.isNotEmpty)
        (AppIcons.bookmarkPlus, appL10n.data('Keep files'), 'keep'),
      if (canSocial && actionsApi.canHide)
        (AppIcons.eyeOff, appL10n.data('Hide for me'), 'hide'),
      if (widget.onDelete != null &&
          (actionsApi?.canDelete(
                m,
                mine: mine,
                moderator: widget.canModerate,
              ) ??
              (mine || widget.canModerate)))
        (AppIcons.trash2, appL10n.data('Delete for everyone'), 'delete'),
      if (!mine && widget.onReport != null)
        (AppIcons.flag, appL10n.data('Report'), 'report'),
      if (actionsApi != null) for (final e in actionsApi.extraMessageActions(m)) (e.$1, e.$2, 'x:${e.$3}'),
    ];
    if (actions.isEmpty) return;
    final picked = await showAppPicker<String>(
      context: context,
      anchor: anchor,
      anchorPoint: at,
      builder: (context) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (final (icon, label, value) in actions)
              ListTile(
                leading: Icon(
                  icon,
                  color: value == 'delete' || value == 'report'
                      ? Theme.of(context).colorScheme.error
                      : null,
                ),
                title: Text(label),
                onTap: () => Navigator.pop(context, value),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (!mounted || picked == null) return;
    if (picked.startsWith('x:')) {
      await _actions?.runMessageAction(context, m, picked.substring(2));
      return;
    }
    switch (picked) {
      case 'reply':
        setState(() {
          _editing = null;
          _replyTo = m;
        });
      case 'react':
        await _pickReaction(m);
      case 'copy':
        await Clipboard.setData(ClipboardData(text: m.body));
        if (mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(context.l10n.copied)));
        }
      case 'edit':
        setState(() {
          _replyTo = null;
          _editing = m;
          input.text = m.body;
        });
      case 'forward':
        final deps = widget.dependencies;
        if (deps != null) {
          final from = _isMine(m) ? 'you' : _senderOf(m).name;
          await showForwardMessageSheet(
            context,
            dependencies: deps,
            message: m,
            fromName: from,
            excludeSpaceId: widget.spaceId,
            excludeRoomId: widget.roomId,
          );
        }
      case 'history':
        final api = _actions;
        final service = widget.dependencies?.service;
        if (api is ServiceChatActions && service != null) {
          await showMessageEditHistory(context, service: service, message: m);
        } else if (api != null) {
          await api.showEditHistory(context, m);
        }
      case 'keep':
        await _keepFiles(m);
      case 'hide':
        await _hideForMe(m);
      case 'delete':
        final ok = await showAppDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            icon: const Icon(AppIcons.trash2),
            title: Text(context.l10n.deleteThisMessage),
            content: Text(context.l10n.itIsRemovedForEveryoneIn),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.cancel),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l10n.delete2),
              ),
            ],
          ),
        );
        if (ok == true) await widget.onDelete?.call(m);
      case 'report':
        await widget.onReport?.call(m);
    }
  }

  Future<void> _pickReaction(RoomMessage m) async {
    final choices = _actions?.reactionChoices() ?? Future.value(const ReactionChoices());
    final mine = {
      for (final r in m.reactions)
        if (r.userId == widget.me) r.emoji,
    };
    final emoji = await showAppPicker<String>(
      context: context,
      isScrollControlled: true,
      builder: (context) => SafeArea(
        child: Padding(
          // Above the keyboard while searching.
          padding: EdgeInsets.fromLTRB(12, 12, 12, 20 + MediaQuery.viewInsetsOf(context).bottom),
          child: ReactionPicker(
            choices: choices,
            mine: mine,
            onPick: (e) => Navigator.pop(context, e),
          ),
        ),
      ),
    );
    if (!mounted || emoji == null) return;
    await _react(m, emoji);
  }

  Future<void> _react(RoomMessage m, String emoji) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.react(m, emoji);
      if (mounted) {
        setState(() => _myReaction[m.id] = emoji);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.reacted(emoji))));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotReact(e))));
      }
    }
  }

  Future<void> _hideForMe(RoomMessage m) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.hide(m);
      if (mounted) {
        setState(() => _hiddenHere.add(m.id));
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.hiddenForYou)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotHide(e))));
      }
    }
  }

  List<RoomMessage> get _visibleMessages => widget.messages
      .where((m) => !_hiddenHere.contains(m.id))
      .toList(growable: false);

  Future<void> _keepFiles(RoomMessage m) async {
    final api = _actions;
    if (api == null) return;
    try {
      await api.keep(m);
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.keptInYourStorage)));
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotKeepFiles(e))));
      }
    }
  }

  Widget _reactionChips(RoomMessage m, Color fg) {
    final counts = <String, int>{};
    for (final r in m.reactions) {
      counts[r.emoji] = (counts[r.emoji] ?? 0) + 1;
    }
    final mine = (_actions?.optimisticReactions ?? true)
        ? _myReaction[m.id]
        : null;
    if (mine != null && mine.isNotEmpty) {
      counts[mine] = (counts[mine] ?? 0) + 1;
    }
    if (counts.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Wrap(
        spacing: 4,
        runSpacing: 4,
        children: [
          for (final e in counts.entries)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
              decoration: ShapeDecoration(
                color: TelegramChat.of(context).fill(_isMine(m)).withValues(alpha: .18),
                shape: const StadiumBorder(),
              ),
              child: Text(
                e.value > 1 ? '${e.key} ${e.value}' : e.key,
                style: const TextStyle(fontSize: AppText.label, height: 1.55),
              ),
            ),
        ],
      ),
    );
  }

  // The banner above the composer while replying to or changing a message.
  Widget _composerBanner() {
    final scheme = Theme.of(context).colorScheme;
    final editing = _editing;
    final target = editing ?? _replyTo!;
    final who = _isMine(target) ? 'yourself' : _senderOf(target).name;
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
        border: BorderDirectional(start: BorderSide(color: scheme.primary, width: 3)),
      ),
      child: Row(
        children: [
          Icon(
            editing != null ? AppIcons.pencil : AppIcons.reply,
            size: 18,
            color: scheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  editing != null ? context.l10n.editMessage : context.l10n.replyTo(who),
                  style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                Text(
                  _quoteText(target),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: editing != null ? context.l10n.cancelEdit : context.l10n.cancelReply,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() {
              if (_editing != null) input.clear();
              _editing = null;
              _replyTo = null;
            }),
            icon: const Icon(AppIcons.close, size: 18),
          ),
        ],
      ),
    );
  }

  static String _quoteText(RoomMessage m) {
    // Strip AG-UI fences so reply quotes don't leak raw ```agui JSON.
    final parsed = parseAgUiBody(parseReplies(m.body).text);
    var body = parsed.caption.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (body.isEmpty && parsed.surface != null) {
      final title = parsed.surface!.title.trim();
      body = title.isNotEmpty ? title : appL10n.interactiveUi;
    }
    if (body.isNotEmpty) return body;
    return m.attachments.isEmpty ? appL10n.message2 : appL10n.attachment2;
  }

  /// The picture of [m]'s sender: as the node sent it with the message, else
  /// the agent's own when it is one of the room's.
  String _avatarOf(RoomMessage m) {
    if (m.senderAvatar.isNotEmpty) return m.senderAvatar;
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId)
        return b.avatar;
    }
    return '';
  }

  /// Prefs key for an agent sender: bot record id when known.
  String _agentPrefsId(RoomMessage m) {
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId) {
        return b.id.isNotEmpty ? b.id : b.accountId;
      }
    }
    return m.senderId;
  }

  /// What a tap on a face does: what the host says, or in Decillion's own chats the profile of who wrote.
  void Function(RoomMessage m)? get _avatarTap {
    final deps = widget.dependencies;
    // A host that brings its own message actions has other people than Decillion's in its chat.
    if (widget.onAvatarTap != null || widget.actions != null || deps == null) return widget.onAvatarTap;
    return (m) {
      final agent = _agentBotOf(m);
      unawaited(agent != null
          ? AppRoutes.current.openEntityProfile(context, deps, section: 'Agents', title: agent.name, id: agent.id)
          : AppRoutes.current.openAccountProfile(context, deps, accountId: m.senderId, handle: _senderOf(m).name));
    };
  }

  Widget _tappableFace(RoomMessage m, Widget face) {
    final tap = _avatarTap;
    // An agent that is not among the room's own has no profile to open.
    final known = _senderOf(m).agent ? (_agentBotOf(m)?.id ?? '') : m.senderId;
    if (tap == null || (widget.onAvatarTap == null && known.isEmpty)) return face;
    return GestureDetector(
      key: ValueKey('avatar-${m.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => tap(m),
      child: face,
    );
  }

  Bot? _agentBotOf(RoomMessage m) {
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId)
        return b;
    }
    return null;
  }

  /// Whether [m] was written by the signed-in user. Assistant/agent replies
  /// can carry the user's own account id, so they never count as mine.
  bool _isMine(RoomMessage m) {
    if (m.senderId != widget.me) return false;
    if (m.senderIsAgent) return false;
    return !_senderOf(m).agent;
  }

  ({String name, bool agent}) _senderOf(RoomMessage m) {
    if (m.agentId.isNotEmpty) {
      for (final b in widget.mentionable) {
        if (b.id == m.agentId || b.accountId == m.agentId) {
          return (name: b.name, agent: true);
        }
      }
      return (
        name: m.senderName.isNotEmpty && m.senderId != widget.me
            ? m.senderName
            : appL10n.data('Decillion assistant'),
        agent: true,
      );
    }
    var sender = _sender(m.senderId);
    if (m.senderName.isNotEmpty &&
        !widget.memberNames.containsKey(m.senderId) &&
        !widget.mentionable.any(
          (b) => b.id == m.senderId || b.accountId == m.senderId,
        )) {
      sender = (name: m.senderName, agent: m.senderIsAgent);
    }
    return sender;
  }

  // The answered message, quoted at the top of a reply.
  Widget _quote(RoomMessage m, Color fg) {
    final original = _byId(m.replyTo);
    final tg = TelegramChat.of(context);
    final mine = _isMine(m);
    final line = tg.line(mine);
    return Container(
      margin: const EdgeInsets.only(bottom: 4),
      padding: const EdgeInsetsDirectional.fromSTEB(8, 2, 6, 3),
      decoration: BoxDecoration(
        color: line.withValues(alpha: .1),
        borderRadius: BorderRadius.circular(4),
        border: BorderDirectional(start: BorderSide(color: line, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (original != null)
            Text(
              _isMine(original) ? context.l10n.you : _senderOf(original).name,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: TelegramChat.nameSize,
                fontWeight: FontWeight.w600,
                color: tg.name(mine),
              ),
            ),
          AutoDirection(
            text: original == null ? '' : _quoteText(original),
            child: Text(
              original == null ? context.l10n.anEarlierMessage : _quoteText(original),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: TelegramChat.nameSize,
                fontStyle: original == null ? FontStyle.italic : FontStyle.normal,
                color: fg,
              ),
            ),
          ),
        ],
      ),
    );
  }

  // ── file attachments ────────────────────────────────────────────────────

  void _showAttachSheet([BuildContext? anchor]) {
    showAppPicker<void>(
      context: context,
      anchor: anchor,
      builder: (context) {
        void close(VoidCallback go) {
          Navigator.pop(context);
          go();
        }

        final tiles = <Widget>[
          if (_actions?.canAttach ?? true) ...[
            _attachOption(context, AppIcons.image, context.l10n.photoGif, () => close(() => _pickFile(_imageTypes))),
            _attachOption(context, AppIcons.video, context.l10n.video, () => close(() => _pickFile(_videoTypes))),
            _attachOption(context, AppIcons.music, context.l10n.audioFile, () => close(() => _pickFile(_audioTypes))),
            _attachOption(context, AppIcons.file, context.l10n.document, () => close(() => _pickFile(_documentTypes))),
          ],
          if (widget.mentionable.isNotEmpty)
            _attachOption(context, AppIcons.at, context.l10n.mentionAnAgent, () {
              Navigator.pop(context);
              _pickMention(this.context);
            }),
          for (final o in widget.attachExtras) _attachOption(context, o.icon, o.label, () => close(o.onTap)),
          // A folder of a project computer, in the prompt's context; the agent works in it there.
          if (_actions?.canPickFolder ?? true) _attachOption(context, AppIcons.folderSymlink, context.l10n.projectFolder, () => close(_attachFolder)),
          if (_actions?.canDesign ?? true) _attachOption(context, AppIcons.spark, context.l10n.designAMessage, () => close(_openDesigner)),
        ];
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SheetTitle(context.l10n.addToMessage),
                // The same size cells in rows of four (three on a narrow screen), so nothing sits alone or shifts.
                LayoutBuilder(builder: (context, box) {
                  final cols = box.maxWidth >= 300 ? 4 : 3;
                  const gap = 8.0;
                  final w = (box.maxWidth - gap * (cols - 1)) / cols;
                  return Wrap(spacing: gap, runSpacing: 14, children: [for (final t in tiles) SizedBox(width: w, child: t)]);
                }),
              ],
            ),
          ),
        );
      },
    );
  }

  /// One cell of the attach sheet: an icon in its tile with its name under it.
  Widget _attachOption(BuildContext context, IconData icon, String label, VoidCallback onTap) {
    final p = context.palette;
    return InkWell(
      onTap: onTap,
      borderRadius: AppShape.borderRadius(context, 16),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(
                color: p.soft,
                borderRadius: BorderRadius.circular(AppShape.inner),
              ),
              child: Icon(icon, color: p.onSoft, size: 22),
            ),
            const SizedBox(height: 6),
            Text(
              label,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppText.label,
                fontWeight: FontWeight.w500,
                height: 1.4,
                color: p.ink,
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<XTypeGroup> get _imageTypes => [
    XTypeGroup(
      label: appL10n.data('Images'),
      mimeTypes: ['image/jpeg', 'image/png', 'image/gif', 'image/webp'],
      extensions: ['jpg', 'jpeg', 'png', 'gif', 'webp'],
    ),
  ];
  static List<XTypeGroup> get _videoTypes => [
    XTypeGroup(
      label: appL10n.data('Videos'),
      mimeTypes: [
        'video/mp4',
        'video/quicktime',
        'video/webm',
        'video/ogg',
        'video/x-msvideo',
      ],
      extensions: ['mp4', 'mov', 'webm', 'ogv', 'avi', 'mkv'],
    ),
  ];
  static List<XTypeGroup> get _audioTypes => [
    XTypeGroup(
      label: appL10n.data('Audio'),
      mimeTypes: [
        'audio/mpeg',
        'audio/mp4',
        'audio/wav',
        'audio/x-wav',
        'audio/ogg',
        'audio/webm',
        'audio/aac',
        'audio/x-m4a',
        'audio/opus',
        'audio/amr',
      ],
      extensions: [
        'mp3',
        'm4a',
        'wav',
        'ogg',
        'oga',
        'opus',
        'webm',
        'aac',
        'amr',
      ],
    ),
  ];
  static List<XTypeGroup> get _documentTypes => [
    XTypeGroup(
      label: appL10n.data('Documents'),
      mimeTypes: [
        'application/pdf',
        'text/plain',
        'text/csv',
        'text/markdown',
        'application/json',
        'application/zip',
        'application/msword',
        'text/html',
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      ],
      extensions: [
        'pdf',
        'txt',
        'md',
        'csv',
        'json',
        'log',
        'doc',
        'docx',
        'xls',
        'xlsx',
        'ppt',
        'pptx',
        'zip',
        'rar',
        '7z',
        'tar',
        'gz',
        'yaml',
        'yml',
        'html',
        'htm',
      ],
    ),
  ];

  /// Direct chats always store attachments via `users.dm_file_upload` keyed by
  /// the peer account id — even after `ensureDirectSpace` binds a desk space.
  /// `spaces.message_send` for Directs still claims `direct_attachments`, so
  /// `spaces.file_upload` ids 400. Person↔person and person↔agent DMs both use
  /// this path.
  Future<void> _pickFile(List<XTypeGroup> types) async {
    final deps = widget.dependencies;
    // Person DMs: users.dm_file_upload (peer account id). Rooms: spaces.file_upload.
    if (deps == null || !(_actions?.canAttach ?? false)) return;
    final XFile? picked;
    try {
      picked = await openFile(acceptedTypeGroups: types);
    } catch (_) {
      return;
    }
    if (picked == null || !mounted) return;
    try {
      final bytes = await picked.readAsBytes();
      if (bytes.isEmpty) return;
      final draft = _DraftAttachment(
        name: picked.name,
        mime: _mimeFromName(picked.name),
        bytes: bytes,
      );
      setState(() => _drafts.add(draft));
      await _uploadDraft(draft);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.readFailed(e))));
    }
  }

  Future<void> _attachFolder() async {
    final deps = widget.dependencies;
    if (deps == null) return;
    final folder = await attachProjectFolder(
      context,
      deps,
      initialSpace: widget.spaceId,
    );
    if (folder == null || !mounted) return;
    final ref = 'folder:${folder['id']}';
    if (_drafts.any((d) => d.fileId == ref)) return;
    setState(
      () => _drafts.add(
        _DraftAttachment(
            name: '${folder['name']}',
            mime: 'inode/directory',
            bytes: Uint8List(0),
          )
          ..fileId = ref
          ..uploaded = true,
      ),
    );
  }

  Future<void> _uploadDraft(_DraftAttachment draft) async {
    final api = _actions;
    if (api == null) return;
    setState(() => draft.uploading = true);
    try {
      final uploaded = await api.upload(
        name: draft.name,
        mime: draft.mime,
        bytes: draft.bytes,
        voice: draft.voice,
        durationMs: draft.durationMs,
        waveform: draft.waveform,
      );
      draft.file = uploaded;
      draft.fileId = uploaded.id;
      draft.uploaded = true;
    } catch (e) {
      draft.error = e.toString();
    } finally {
      // The upload finished (success or failure) — stop the spinner.
      draft.uploading = false;
      if (mounted) setState(() {});
    }
  }

  /// Empty composer → record a voice note (Decillion: send button is a mic).
  bool get _canRecordVoice {
    final api = _actions;
    if (api == null || widget.composerNotice != null) {
      return false;
    }
    // Saved notes use live voice / dictation, not chat voice notes.
    if (widget.saved) return false;
    if (_sending || _editing != null || _voicePhase != null) return false;
    if (input.text.trim().isNotEmpty || _drafts.isNotEmpty) return false;
    // Person DMs / notes, project rooms, or a connected network's chat that takes voice.
    return api.canRecordVoice;
  }

  Future<void> _startVoiceMessage() async {
    if (!_canRecordVoice) return;
    final recorder = VoiceMessageRecorder();
    try {
      await recorder.start();
    } catch (e) {
      await recorder.dispose();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return;
    }
    if (!mounted) {
      await recorder.dispose();
      return;
    }
    setState(() {
      _voiceRecorder = recorder;
      _voicePhase = 'recording';
      _voiceFile = null;
      _voiceStartedAt = recorder.startedAt;
    });
  }

  Future<void> _stopVoiceForPreview() async {
    final recorder = _voiceRecorder;
    if (recorder == null || _voicePhase != 'recording') return;
    try {
      final file = await recorder.stop();
      if (!mounted) return;
      if (!voiceLongEnough(file.durationMs)) {
        await _cancelVoiceMessage();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.thatWasTooShortTapThe,
            ),
          ),
        );
        return;
      }
      setState(() {
        _voicePhase = 'stopped';
        _voiceFile = file;
      });
    } catch (e) {
      await _cancelVoiceMessage();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.recordFailed(e))));
    }
  }

  Future<void> _cancelVoiceMessage() async {
    final recorder = _voiceRecorder;
    _voiceRecorder = null;
    _voicePhase = null;
    _voiceFile = null;
    if (recorder != null) {
      try {
        await recorder.cancel();
      } catch (_) {}
      try {
        await recorder.dispose();
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  Future<void> _sendVoiceMessage() async {
    final deps = widget.dependencies;
    if (deps == null || _sending) return;
    var file = _voiceFile;
    final recorder = _voiceRecorder;
    if (file == null && recorder != null && _voicePhase == 'recording') {
      try {
        file = await recorder.stop();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.recordFailed(e))));
        return;
      }
    }
    if (file == null) return;
    if (!voiceLongEnough(file.durationMs)) {
      await _cancelVoiceMessage();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.thatWasTooShortTapThe,
          ),
        ),
      );
      return;
    }
    setState(() {
      _sending = true;
      _voicePhase = null;
      _voiceFile = null;
      _voiceRecorder = null;
    });
    try {
      await recorder?.dispose();
    } catch (_) {}
    try {
      final draft = _DraftAttachment(
        name: file.name,
        mime: file.mime,
        bytes: file.bytes,
        // Only a store that keeps voice notes as such takes the length and waveform.
        voice: _actions?.storesVoice ?? false,
        durationMs: file.durationMs,
        waveform: file.waveform,
      );
      await _uploadDraft(draft);
      if (!draft.uploaded || draft.fileId.isEmpty) {
        throw StateError(draft.error ?? appL10n.uploadFailed);
      }
      await widget.onSend?.call('', const [], [
        draft.fileId,
      ], replyTo: _replyTo?.id ?? '');
      if (!mounted) return;
      setState(() => _replyTo = null);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.voiceSendFailed(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  Future<void> _removeDraft(_DraftAttachment draft) async {
    // Best-effort cleanup of the uploaded file so cancelled drafts don't leak
    // into the workspace file library.
    // An attached folder stays shared; only uploaded files are removed.
    if (draft.uploaded &&
        draft.fileId.isNotEmpty &&
        !draft.fileId.startsWith('folder:')) {
      try {
        final api = _actions;
        if (api != null && draft.file != null) await api.discard(draft.file!);
      } catch (_) {}
    }
    if (mounted) setState(() => _drafts.remove(draft));
  }

  Widget _draftChip(_DraftAttachment d) {
    return Container(
      width: 160,
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
      decoration: BoxDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        borderRadius: AppShape.borderRadius(context, 12),
      ),
      child: Row(
        children: [
          if (d.bytes.isNotEmpty && d.mime.startsWith('image/'))
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: Image.memory(
                d.bytes,
                width: 30,
                height: 30,
                fit: BoxFit.cover,
              ),
            )
          else
            Icon(
              d.mime == 'inode/directory'
                  ? AppIcons.folderSymlink
                  : d.mime.startsWith('audio/')
                  ? AppIcons.mic
                  : d.mime.startsWith('video/')
                  ? AppIcons.video
                  : AppIcons.file,
              size: 22,
              color: AppColors.primaryOf(context),
            ),
          const SizedBox(width: 7),
          Expanded(
            child: d.uploading
                ? const SizedBox(
                    width: 12,
                    height: 12,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : d.error != null
                ? Icon(
                    AppIcons.circleAlert,
                    color: AppColors.dangerOf(context),
                    size: 16,
                  )
                : Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        d.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: AppText.small,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        context.l10n.readyToSend,
                        style: TextStyle(
                          fontSize: AppText.small,
                          color: AppColors.successOf(context),
                        ),
                      ),
                    ],
                  ),
          ),
          const SizedBox(width: 3),
          IconButton(
            visualDensity: VisualDensity.compact,
            iconSize: 14,
            onPressed: () => _removeDraft(d),
            icon: const Icon(AppIcons.close),
          ),
        ],
      ),
    );
  }

  Widget _olderLoading() {
    if (!widget.loadingOlder && !widget.hasMore) {
      return const SizedBox.shrink();
    }
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Center(
        child: widget.loadingOlder
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const SizedBox(height: 18),
      ),
    );
  }

  /// The message rows with the host's own entries placed among them by time.
  List<Widget> _withExtras(List<RoomMessage> messages, List<Widget> rows) {
    if (widget.extraEntries.isEmpty) return rows;
    final extras = [...widget.extraEntries]
      ..sort((a, b) => a.at.compareTo(b.at));
    final out = <Widget>[];
    var e = 0;
    for (var i = 0; i < messages.length; i++) {
      while (e < extras.length &&
          !extras[e].at.isAfter(messages[i].createdAt)) {
        out.add(extras[e++].child);
      }
      out.add(rows[i]);
    }
    while (e < extras.length) {
      out.add(extras[e++].child);
    }
    return out;
  }

  Widget _emptyState() => widget.loadError == null
      ? const _NoMessages()
      : _MessagesFailed(reason: widget.loadError!, onRetry: widget.onRetryLoad);

  List<Widget> _messageChildren(
    BuildContext context,
    List<RoomMessage> messages,
    Widget? working, {
    bool withHeader = false,
  }) {
    return [
      if (withHeader) ...[_chatHeader(), const SizedBox(height: 10)],
      if (widget.hasMore || widget.loadingOlder) _olderLoading(),
      if (messages.isEmpty && working == null && widget.typing.isEmpty)
        (widget.loading
            ? const SkeletonMessages(
                count: 5,
                scrollable: false,
                padding: EdgeInsets.zero,
              )
            : _emptyState())
      else ...[
        ..._withExtras(
          messages,
          List.generate(
            messages.length,
            (i) {
              final bubble = _chatBubble(
                context,
                messages[i],
                previous: i == 0 ? null : messages[i - 1],
                next: i + 1 < messages.length ? messages[i + 1] : null,
              );
              return messages[i].id != _revealed
                  ? bubble
                  : KeyedSubtree(
                      key: _revealedKey,
                      child: _Flash(key: ValueKey(_reveals), child: bubble),
                    );
            },
          ),
        ),
        if (working != null) working,
        if (widget.typing.isNotEmpty) _typingRow(),
      ],
    ];
  }

  Widget _messageList({
    required EdgeInsets padding,
    required List<Widget> children,
  }) => LayoutBuilder(
    builder: (context, box) {
      // A wide pane keeps the talk in one column that is easy to read.
      final spare = (box.maxWidth - ChatMetrics.column) / 2;
      return _ChatList(
        atEnd: context.flatDesign,
        controller: _chatScroll,
        cacheExtent: _messageCacheExtent,
        padding: context.flatDesign && spare > padding.left
            ? padding.copyWith(left: spare, right: spare)
            : padding,
        children: children,
      );
    },
  );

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
      return _Panel(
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
                          12,
                          widget.topContentInset + ChatMetrics.gap,
                          12,
                          bottomPad - 10,
                        ),
                        child: _emptyState(),
                      )
                    : _messageList(
                        padding: EdgeInsets.fromLTRB(
                          12,
                          widget.topContentInset + ChatMetrics.gap,
                          12,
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
    return _Panel(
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
                      padding: const EdgeInsets.all(12),
                      children: _messageChildren(context, messages, working),
                    ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
            child: _composer(),
          ),
        ],
      ),
    );
  }

  CustomPainter _wall(BuildContext context) => context.flatDesign
      ? ChatWallPainter(context.palette)
      : _ChatPatternPainter(
          Theme.of(context).colorScheme.primary,
          widget.room,
        );

  /// The one place the room's work shows: below the last message, who is
  /// working and on what (or the answer being written), and how much waits.
  Widget? _workingIndicator() {
    final work = _work;
    final waiting = work?.queued.length ?? 0;
    final draft = work?.drafting;
    final task = (work?.running ?? const <WorkRun>[]).firstOrNull?.prompt ?? '';
    final open = work == null
        ? null
        : () => unawaited(
            showRoomWork(
              context,
              work,
              onRunAgain: widget.onSend == null ? null : _runAgain,
              onHide: widget.chrome?.hideWork,
            ),
          );
    if (draft != null) {
      return _WorkingIndicator(
        task: task,
        onOpen: open,
        agent: draft.agent,
        draft: draft.draft,
        waiting: waiting,
      );
    }
    final activity = work?.activity ?? const <LiveActivity>[];
    if (activity.isNotEmpty) {
      return _WorkingIndicator(
        task: task,
        onOpen: open,
        agent: activity.first.agent,
        detail: activity.first.detail,
        waiting: waiting,
      );
    }
    final running = work?.running ?? const <WorkRun>[];
    if (running.isNotEmpty) {
      return _WorkingIndicator(
        task: task,
        onOpen: open,
        agent: running.first.botName,
        detail: widget.workingDetail,
        waiting: waiting,
      );
    }
    if (waiting > 0) {
      return _WorkingIndicator(
        task: work!.queued.first.prompt,
        onOpen: open,
        agent: work.queued.first.botName,
        detail: context.l10n.waitingToStart,
        waiting: waiting - 1,
      );
    }
    if (widget.working.isNotEmpty) {
      return _WorkingIndicator(
        task: task,
        onOpen: open,
        agent: widget.working,
        detail: widget.workingDetail,
      );
    }
    return null;
  }

  Widget _typingRow() {
    final scheme = Theme.of(context).colorScheme;
    final names = widget.typing;
    final who = names.length == 1
        ? context.l10n.isTyping(names.first)
        : names.length == 2
        ? context.l10n.andAreTyping(names[0], names[1])
        : context.l10n.severalPeopleAreTyping;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(6, 8, 6, 4),
      child: Text(
        who,
        style: TextStyle(
          fontSize: AppText.label,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }

  Widget _chatHeader() {
    final scheme = Theme.of(context).colorScheme;
    final deps = widget.dependencies;
    final count = widget.messages.where((m) => m.kind != 'log').length;
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 8, 12),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          children: [
            if (widget.leading != null) ...[
              widget.leading!,
              const SizedBox(width: 4),
            ],
            widget.avatar ??
                Container(
                  width: 42,
                  height: 42,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: ThemeRoles.wellFill(context),
                    borderRadius: BorderRadius.circular(
                      AppShape.controlOf(context),
                    ),
                  ),
                  child: Text(
                    widget.room.isEmpty ? 'R' : widget.room[0].toUpperCase(),
                    style: TextStyle(
                      fontSize: AppText.lead,
                      fontWeight: FontWeight.w700,
                      color: ThemeRoles.selectedInk(context),
                    ),
                  ),
                ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    widget.room,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: AppText.lead,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  if (widget.threadTitle.isNotEmpty)
                    Text(
                      context.l10n.thread(widget.threadTitle),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.small,
                        fontWeight: FontWeight.w700,
                        color: scheme.primary,
                      ),
                    )
                  else
                    Text(
                      widget.subtitle ??
                          (count == 0 ? appL10n.data('Live room') : appL10n.messagesCountPlural(count)),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                ],
              ),
            ),
            ..._roomTools(
              deps,
              compact: !_roomToolsFit(deps, constraints.maxWidth),
            ),
            ...widget.headerActions,
          ],
        ),
      ),
    );
  }

  /// Whether the header's [width] holds its avatar, a readable title, the
  /// room tools as buttons and the host's actions; when not, the tools fold
  /// into one menu.
  bool _roomToolsFit(AppDependencies? deps, double width) {
    const avatar = 42 + 12, title = 110, tool = 44.0, action = 40.0;
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null &&
        deps != null;
    final needed =
        avatar +
        title +
        (widget.leading != null ? 44 : 0) +
        tool * (threads ? 3 : 2) +
        action * widget.headerActions.length;
    return width >= needed;
  }

  /// The room's own header tools: its threads, the agents' work and its
  /// routines. A narrow header (a phone) folds them into one menu, so the
  /// title keeps its room and nothing runs past the edge.
  List<Widget> _roomTools(AppDependencies? deps, {required bool compact}) {
    final threads =
        widget.threadRoomId.isNotEmpty &&
        widget.onThread != null &&
        deps != null;
    final threadsLabel = widget.threadTitle.isEmpty
        ? context.l10n.threads
        : context.l10n.threadsIn(widget.threadTitle);
    Future<void> openThreads() async {
      final picked = await showRoomThreads(
        context,
        service: deps!.service,
        spaceId: widget.spaceId,
        roomId: widget.threadRoomId,
        currentId: widget.roomId,
      );
      if (picked != null && mounted) widget.onThread?.call(picked);
    }

    final openWork = _work == null
        ? null
        : () => showRoomWork(
            context,
            _work!,
            onRunAgain: widget.onSend == null ? null : _runAgain,
          );
    final openRoutines = deps == null
        ? null
        : () => showRoutinesSheet(
            context,
            deps,
            widget.spaceId,
            widget.roomId,
            widget.room,
          );

    if (compact) {
      return [
        PopupMenuButton<VoidCallback>(
          tooltip: context.l10n.roomActions,
          icon: const Icon(AppIcons.moreHorizontal, size: 20),
          onSelected: (run) => run(),
          itemBuilder: (_) => [
            if (threads)
              PopupMenuItem(
                value: () => unawaited(openThreads()),
                child: ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(AppIcons.messagesSquare, size: 18),
                  title: Text(threadsLabel),
                ),
              ),
            PopupMenuItem(
              value: openWork ?? () {},
              enabled: openWork != null,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.history, size: 18),
                title: Text(context.l10n.work),
              ),
            ),
            PopupMenuItem(
              value: openRoutines ?? () {},
              enabled: openRoutines != null,
              child: ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                leading: const Icon(AppIcons.clock, size: 18),
                title: Text(context.l10n.routines),
              ),
            ),
          ],
        ),
      ];
    }
    return [
      if (threads) ...[
        IconButton.filledTonal(
          tooltip: threadsLabel,
          visualDensity: VisualDensity.compact,
          isSelected: widget.threadTitle.isNotEmpty,
          onPressed: openThreads,
          icon: const Icon(AppIcons.messagesSquare, size: 18),
          selectedIcon: const Icon(AppIcons.messagesSquare, size: 18),
        ),
        const SizedBox(width: 4),
      ],
      IconButton.filledTonal(
        tooltip: context.l10n.work,
        visualDensity: VisualDensity.compact,
        onPressed: openWork,
        icon: const Icon(AppIcons.history, size: 18),
      ),
      const SizedBox(width: 4),
      IconButton.filledTonal(
        tooltip: context.l10n.routines,
        visualDensity: VisualDensity.compact,
        onPressed: openRoutines,
        icon: const Icon(AppIcons.clock, size: 18),
      ),
    ];
  }

  /// Default single-line message composer height (Material control size).
  static const double _composerHeight = 56;

  /// Shared size for attach / mention / dictate / send in the composer row.
  static const double _composerIconSize = 40;

  /// Uniform gap between composer icon buttons (and the field).
  static const double _composerIconGap = 4;

  ButtonStyle _composerIconStyle({
    Color? backgroundColor,
    Color? foregroundColor,
  }) => IconButton.styleFrom(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    minimumSize: const Size(_composerIconSize, _composerIconSize),
    maximumSize: const Size(_composerIconSize, _composerIconSize),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
  );

  ButtonStyle _composerSendStyle({
    Color? backgroundColor,
    Color? foregroundColor,
  }) => _composerIconStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
  );

  Widget _composer() {
    final scheme = Theme.of(context).colorScheme;
    final shell = ThemeChrome.inputShell(context, elevated: widget.flat);
    final notice = widget.composerNotice;
    if (notice != null) {
      if (widget.composerBar case final Widget bar) return bar;
      return Container(
        constraints: const BoxConstraints(minHeight: _composerHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: context.flatDesign ? context.palette.card : shell.color,
          borderRadius: context.flatDesign
              ? BorderRadius.circular(AppShape.card)
              : shell.radius,
        ),
        child: Row(
          children: [
            Icon(AppIcons.blocked, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                notice,
                style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }
    final work = _work;
    final hasChrome =
        _drafts.isNotEmpty ||
        _mentions.isNotEmpty ||
        _editing != null ||
        _replyTo != null ||
        (widget.keyboardPanel != null && _kbOpen) ||
        (_editing == null &&
            _voicePhase == null &&
            PromptCommandSuggestions.matches(input.text)) ||
        _voicePhase != null;
    final inputRow = _composerInputRow(scheme);
    final flat = context.flatDesign;
    Widget shelled(Widget child) => flat
        ? ChatIsland(solid: true, child: child)
        : Material(
            color: shell.color,
            elevation: shell.elevation,
            shadowColor: Colors.black.withValues(alpha: .25),
            borderRadius: shell.radius,
            clipBehavior: Clip.antiAlias,
            child: child,
          );
    final box = shelled(
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: flat ? 8 : math.max(6.0, shell.padding.left * 0.75),
          vertical: hasChrome ? 6 : 0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_drafts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final d in _drafts) _draftChip(d)],
                  ),
                ),
              ),
            if (_mentions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final id in _mentions)
                        InputChip(
                          visualDensity: VisualDensity.compact,
                          shape: const StadiumBorder(),
                          avatar: const Icon(
                            AppIcons.bot,
                            size: 16,
                          ),
                          label: Text(
                            '@${_mentionNames[id] ?? id}',
                            style: const TextStyle(fontSize: AppText.small),
                          ),
                          onDeleted: () => _removeMention(id),
                        ),
                    ],
                  ),
                ),
              ),
            if (_editing != null || _replyTo != null) _composerBanner(),
            if (_editing == null &&
                _voicePhase == null &&
                PromptCommandSuggestions.matches(input.text))
              PromptCommandSuggestions(
                typed: input.text,
                onPick: _pickCommand,
                extra: widget.botCommands,
                showDefaults: widget.botCommands.isEmpty,
              ),
            if (_voicePhase != null)
              VoiceRecorderBar(
                phase: _voicePhase!,
                startedAt: _voiceStartedAt,
                level: () => _voiceRecorder?.level ?? 0,
                file: _voiceFile,
                onStop: () => unawaited(_stopVoiceForPreview()),
                onCancel: () => unawaited(_cancelVoiceMessage()),
                onSend: () => unawaited(_sendVoiceMessage()),
                onLimit: () => unawaited(_stopVoiceForPreview()),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _composerHeight),
                child: inputRow,
              ),
            if (widget.keyboardPanel != null && _kbOpen && _voicePhase == null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: math.min(300, MediaQuery.sizeOf(context).height * .38)),
                child: SingleChildScrollView(
                  key: const ValueKey('bot-keyboard'),
                  padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
                  child: widget.keyboardPanel!,
                ),
              ),
          ],
        ),
      ),
    );
    final deps = widget.dependencies;
    final banner = widget.suggestions && deps != null
        ? Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SuggestionBanner(
              dependencies: deps,
              onOpenTasks: () => showTasksPanel(context, deps),
            ),
          )
        : null;
    if (work == null && banner == null) return box;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (banner != null) banner,
        if (work != null)
          RoomWorkNeeds(work: work, onAnswer: _answer, onRunAgain: _runAgain),
        box,
      ],
    );
  }

  /// One-row bar: attach / mention, the text field, mic and send.
  Widget _composerInputRow(ColorScheme scheme) {
    final api = _actions;
    final muted = context.palette.muted;
    final canAttach =
        !_sending &&
        (api == null ||
            api.canAttach ||
            api.canPickFolder ||
            api.canDesign ||
            widget.mentionable.isNotEmpty ||
            widget.attachExtras.isNotEmpty);
    final attach = _composerAction(
      AppIcons.plus,
      context.l10n.attachFile,
      canAttach ? (ctx) => _showAttachSheet(ctx) : null,
    );
    final field = TextField(
      controller: input,
      enabled: !_sending,
      focusNode: _inputFocus,
      onSubmitted: _submit,
      onChanged: _typed,
      minLines: 1,
      maxLines: 5,
      textInputAction: TextInputAction.send,
      style: const TextStyle(fontSize: AppText.body),
      decoration: InputDecoration(
        hintText: (_work?.questions.isNotEmpty ?? false)
            ? context.l10n.answer2(_work!.questions.first.agent)
            : widget.hint.isEmpty
            ? inlineText(
                context,
                'Message ${widget.room}',
                'پیام به ${widget.room}',
              )
            : context.l10n.data(widget.hint),
        hintMaxLines: 1,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        hintStyle: TextStyle(
          fontSize: AppText.body,
          fontWeight: FontWeight.w400,
          color: muted,
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
      ),
    );
    // While agents work, an empty composer's button stops them.
    final stop =
        _busy &&
        !_sending &&
        _editing == null &&
        input.text.trim().isEmpty &&
        _drafts.isEmpty;
    // The mic records a voice message while nothing is written, and takes down
    // what is said into a message that has begun.
    final recordVoice = !stop && _canRecordVoice;
    Widget send;
    if (stop) {
      send = IconButton.filled(
        tooltip: context.l10n.stopTheWorkInProgress,
        style: _composerSendStyle(
          backgroundColor: scheme.error,
          foregroundColor: scheme.onError,
        ),
        onPressed: (_work?.stopping ?? false) ? null : _stopWork,
        icon: Icon(AppIcons.squareFilled, size: 18, color: scheme.onError),
      );
    } else {
      send = IconButton.filled(
        tooltip: widget.sendMenu.isNotEmpty && _editing == null ? null : context.l10n.send,
        style: _composerSendStyle(),
        onPressed: _sending ? null : () => _submit(input.text),
        icon: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(AppIcons.send, size: 20),
      );
      if (widget.sendMenu.isNotEmpty && _editing == null) {
        // The button's own tooltip would take the long press: the tooltip is kept, but only shown by hovering.
        send = GestureDetector(
          key: const ValueKey('send-options'),
          onLongPress: _sending || (input.text.trim().isEmpty && _drafts.isEmpty) ? null : _sendOptions,
          onSecondaryTap: _sending || (input.text.trim().isEmpty && _drafts.isEmpty) ? null : _sendOptions,
          child: Tooltip(message: context.l10n.send, triggerMode: TooltipTriggerMode.manual, child: ExcludeSemantics(child: send)),
        );
      }
    }
    final deps = widget.dependencies;
    final mic = recordVoice
        ? IconButton(
            tooltip: context.l10n.recordAVoiceMessage,
            style: _composerIconStyle(foregroundColor: muted),
            onPressed: _sending ? null : () => unawaited(_startVoiceMessage()),
            icon: const Icon(AppIcons.mic, size: 22),
          )
        : deps == null || _sending || _editing != null
        ? null
        : DictationButton(
            dependencies: deps,
            onText: _dictated,
            style: _composerIconStyle(foregroundColor: muted),
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: _composerIconGap,
      children: [
        attach,
        Expanded(child: field),
        if (widget.keyboardPanel != null && _voicePhase == null)
          IconButton(
            key: const ValueKey('bot-keyboard-toggle'),
            tooltip: _kbOpen ? context.l10n.botKeyboardHide : context.l10n.botKeyboardShow,
            style: _composerIconStyle(foregroundColor: muted),
            onPressed: _toggleBotKeyboard,
            icon: Icon(_kbOpen ? AppIcons.keyboard : AppIcons.layoutGrid, size: 22),
          ),
        ?mic,
        send,
      ],
    );
  }

  /// Puts dictated text where the cursor is; the person sends it.
  void _dictated(String text) {
    final value = input.value;
    final at = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    final before = value.text.substring(0, at);
    final spaced = before.isEmpty || before.endsWith(' ') ? text : ' $text';
    input.value = TextEditingValue(
      text: before + spaced + value.text.substring(end),
      selection: TextSelection.collapsed(offset: at + spaced.length),
    );
    _typed(input.text);
  }

  Widget _composerAction(
    IconData icon,
    String tooltip,
    void Function(BuildContext)? onTap,
  ) => Builder(
    builder: (ctx) => IconButton(
      tooltip: tooltip,
      style: _composerIconStyle(foregroundColor: ctx.palette.muted),
      onPressed: onTap == null ? null : () => onTap(ctx),
      icon: Icon(icon, size: 22),
    ),
  );

  // Resolves a sender id to a display name: the agents in the workspace are
  // known by name, other members fall back to a short id.
  ({String name, bool agent}) _sender(String id) {
    for (final b in widget.mentionable) {
      if (b.id == id || b.accountId == id) {
        return (name: b.name, agent: true);
      }
    }
    final known = widget.memberNames[id];
    if (known != null && known.isNotEmpty) return (name: known, agent: false);
    if (id.isEmpty) return (name: appL10n.data('Unknown'), agent: false);
    return (
      name: id.length > 8 ? 'Member ${id.substring(id.length - 4)}' : id,
      agent: false,
    );
  }

  Widget _chatBubble(
    BuildContext context,
    RoomMessage m, {
    RoomMessage? previous,
    RoomMessage? next,
  }) {
    // Microtool replies (kind tool) are for the desk / command path —
    // never list them in chat (they are not conversation).
    if (m.kind == 'tool') {
      return const SizedBox.shrink();
    }
    // Agentic-flow content (buddy's plans, dispatches, tool/sandbox outputs)
    // renders as a collapsible log section rather than a chat bubble.
    if (m.kind == 'log') {
      return _LogSection(
        title: _logTitle(m.body),
        body: m.body,
        expanded: _expandedLogs.contains(m.id),
        onToggle: () => _toggleLog(m.id),
        dependencies: widget.dependencies,
      );
    }
    final scheme = Theme.of(context).colorScheme;
    final mine = _isMine(m);
    // Consecutive messages from the same sender are grouped: they sit close
    // together, and only the first shows the sender.
    bool sameRun(RoomMessage? o) =>
        o != null &&
        o.kind != 'log' &&
        o.kind != 'tool' &&
        o.senderId == m.senderId &&
        o.senderIsAgent == m.senderIsAgent &&
        o.createdAt.difference(m.createdAt).inMinutes.abs() < 5;
    final continued = sameRun(previous);
    final joinedBelow = sameRun(next);
    final time = localDigits(context, _msgTime(m.createdAt));
    final deps = widget.dependencies;
    final sender = _senderOf(m);
    final seen =
        mine &&
        widget.receipts &&
        widget.peerSeenAt != null &&
        !m.createdAt.isAfter(widget.peerSeenAt!);
    // Every person's message sits in a bubble (yours tinted, theirs neutral);
    // what an agent writes is long-form and stays plain text on the page, under
    // its name. A direct chat has no avatars or names: it is two people.
    final flat = context.flatDesign;
    final boxed = !sender.agent || (flat && !widget.plainAgents);
    final tg = TelegramChat.of(context);
    // Telegram's own ink on its own bubbles; what an agent writes sits on the page, so it keeps the theme's.
    final fg = boxed ? tg.text(mine) : scheme.onSurface;
    final faint = boxed ? tg.time(mine) : fg.withValues(alpha: .6);
    final bool direct = widget.receipts || (flat && widget.twoPeople);
    final images = m.attachments.where((f) => f.isImage && !f.isFolder).toList();
    final hasText = m.body.trim().isNotEmpty;
    // A photo (or photos) alone is the whole bubble: a thin frame, the time on the picture.
    final framing = boxed ? (widget.bodyFraming?.call(m) ?? BodyFraming.none) : BodyFraming.none;
    final custom = widget.bodyBuilder?.call(context, m, fg);
    final photoOnly = boxed && custom != null && framing == BodyFraming.mediaOnly && m.replyTo.isEmpty && !m.edited ||
        boxed &&
        images.isNotEmpty &&
        images.length == m.attachments.length &&
        !hasText &&
        m.replyTo.isEmpty &&
        widget.bodyBuilder == null &&
        !m.edited;
    final media = m.attachments.where((f) => (f.isImage || f.isVideo) && !f.isFolder).toList();
    final withPhoto = boxed && (media.isNotEmpty || (custom != null && (framing == BodyFraming.mediaOnly || framing == BodyFraming.mediaTop)));
    final stampInBody = !flat && custom != null && framing == BodyFraming.plain;
    // A short plain line carries its time on the same line (as Telegram does), not on a line of its own.
    // The app's own design gives the time a line of its own under every message.
    final inlineStamp = !flat &&
        boxed &&
        !withPhoto &&
        m.attachments.isEmpty &&
        m.replyTo.isEmpty &&
        widget.bodyBuilder == null &&
        hasText &&
        !RegExp(r'[`*_#>\[|]').hasMatch(m.body) &&
        (deps == null || _proxyPathIn(m.body) == null) &&
        m.reactions.isEmpty;
    // What the assistant writes is a page to read: no time under it.
    final lineStamp = (flat && boxed) || (!flat && !photoOnly && !inlineStamp && !stampInBody);
    final stampReserve = (m.edited ? 64.0 : 34.0) + (mine && widget.receipts ? 20 : 0);
    // The time sits at the end of the text it belongs to: an English message in the Persian app ends on the right, a
    // Persian one in the English app on the left, whatever the app's own direction is.
    final bodyDir = flat
        ? Directionality.of(context)
        : scriptDirectionOf(m.body) ?? Directionality.of(context);
    final width = MediaQuery.sizeOf(context).width;
    // What an agent writes is long: it takes the line's whole width.
    final bubbleMax = sender.agent
        ? 540.0
        : TelegramChat.maxBubble(width, flat: flat);
    final photoWidth = bubbleMax.clamp(200.0, 300.0) - (flat ? 8 : 0);

    Widget stamp({required bool onPhoto}) {
      final ink = onPhoto ? Colors.white : faint;
      final label = m.edited
          ? _EditedLabel(
              time: time,
              color: ink,
              onTap: deps == null || !(_actions?.canViewEditHistory ?? true)
                  ? null
                  : () {
                      final api = _actions;
                      if (api is ServiceChatActions) {
                        showMessageEditHistory(context, service: deps.service, message: m);
                      } else {
                        api?.showEditHistory(context, m);
                      }
                    },
            )
          : Text(time, textDirection: TextDirection.ltr, style: TextStyle(fontSize: TelegramChat.timeSize, height: flat ? 1.55 : 1.1, color: ink));
      final row = Directionality(
        textDirection: onPhoto ? Directionality.of(context) : bodyDir,
        child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          label,
          // In a direct chat, the caller's messages show whether the other side has read them.
          if (mine && widget.receipts) ...[
            const SizedBox(width: 3),
            Icon(
              seen ? AppIcons.checkCheck : AppIcons.check,
              size: 15,
              semanticLabel: seen ? context.l10n.seen : context.l10n.sent,
              color: onPhoto ? Colors.white : (boxed ? tg.checkOut : faint),
            ),
          ],
        ],
      ));
      if (!onPhoto) return row;
      return Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: .42),
          borderRadius: BorderRadius.circular(10),
        ),
        child: row,
      );
    }

    Widget attachment(RoomMessage msg, UploadedFile f, {Widget? overlay}) => AttachmentBubble(
          file: f,
          headers: _actions?.mediaHeaders ?? const {},
          resolveUrl: _actions == null
              ? null
              : (file) => _actions!.mediaUrl(file) ?? file.contentUrl,
          fetchBytes: (file) =>
              _actions?.mediaBytes(file) ?? Future.value(Uint8List(0)),
          mine: mine,
          compact: boxed && f.isImage,
          radius: flat && withPhoto
              ? 14
              : photoOnly
              ? TelegramChat.mediaRadius
              : 0,
          maxWidth: boxed && (f.isImage || f.isVideo) ? photoWidth : 240,
          overlay: overlay,
        );

    // The text of a bubble keeps its own side padding when a photo takes the frame's edge.
    Widget pad(Widget w) => withPhoto
        ? Padding(
            padding: flat
                ? const EdgeInsets.symmetric(horizontal: 8, vertical: 1)
                : const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
            child: w,
          )
        : w;

    // A photo alone is just the picture, softly rounded; a photo with words fills the top of the bubble edge to edge.
    final bubble = Container(
      clipBehavior: withPhoto && !photoOnly ? Clip.antiAlias : Clip.none,
      padding: !boxed
          ? (flat
                ? const EdgeInsets.symmetric(horizontal: 6, vertical: 4)
                : const EdgeInsets.symmetric(vertical: 2))
          : flat
          ? (withPhoto
                ? const EdgeInsets.all(4)
                : const EdgeInsets.symmetric(horizontal: 12, vertical: 8))
          : withPhoto
          ? (photoOnly ? EdgeInsets.zero : const EdgeInsets.only(bottom: 4))
          : TelegramChat.padding,
      decoration: boxed && (flat || !photoOnly)
          ? ThemeChrome.messageBubble(
              context,
              mine: mine,
              joinedAbove: continued,
              joinedBelow: joinedBelow,
            )
          : null,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: fg,
          fontSize: TelegramChat.textSize,
          height: !flat ? 1.25 : (boxed ? 1.55 : 1.75),
        ),
        child: Stack(
          children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (boxed && !mine && !direct && !continued)
              pad(
                Padding(
                  padding: const EdgeInsets.only(bottom: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Flexible(
                        child: Text(
                          sender.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: TelegramChat.nameSize,
                            fontWeight: FontWeight.w600,
                            color: tg.sender(context, m.senderId),
                          ),
                        ),
                      ),
                      if (sender.agent) ...[
                        const SizedBox(width: 4),
                        const _AiTag(),
                      ],
                    ],
                  ),
                ),
              ),
            if (m.replyTo.isNotEmpty) pad(_quote(m, fg)),
            if (custom != null)
              withPhoto
                  ? (photoOnly
                        ? (flat
                              ? custom
                              : Stack(children: [custom, PositionedDirectional(end: 7, bottom: 6, child: stamp(onPhoto: true))]))
                        : custom)
                  : stampInBody
                  ? BubbleStamp(
                      reserve: (m.edited ? 64 : 34) + (mine && widget.receipts ? 20 : 0),
                      stamp: stamp(onPhoto: false),
                      child: pad(custom),
                    )
                  : pad(custom)
            else ...[
              for (var i = 0; i < m.attachments.length; i++)
                Padding(
                  padding: EdgeInsets.only(bottom: photoOnly ? (i == m.attachments.length - 1 ? 0 : (flat ? 4 : 3)) : 4),
                  child: attachment(
                    m,
                    m.attachments[i],
                    overlay: !flat && photoOnly && i == m.attachments.length - 1
                        ? stamp(onPhoto: true)
                        : null,
                  ),
                ),
              if (hasText && inlineStamp)
                // The time rides at the end of the last line (or under it when the line is full): the bubble is only as wide as its text.
                Directionality(
                  textDirection: bodyDir,
                  child: Stack(
                  children: [
                    Text.rich(
                        TextSpan(
                          children: [
                            TextSpan(text: m.body.trim()),
                            WidgetSpan(
                              alignment: PlaceholderAlignment.bottom,
                              child: SizedBox(width: (m.edited ? 64 : 34) + (mine && widget.receipts ? 20 : 0), height: 14),
                            ),
                          ],
                        ),
                      ),
                    PositionedDirectional(end: 0, bottom: 1, child: stamp(onPhoto: false)),
                  ],
                ))
              else if (hasText)
                for (final w in _agUiBody(context, m, deps, fg))
                  pad(AutoDirection(text: m.body, child: w)),
            ],
            // A gateway proxy message gets an "open in webview" button
            // so the room's users can view the page served from the
            // sandbox behind it.
            if (deps != null && _proxyPathIn(m.body) != null)
              pad(
                Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: _ProxyOpenButton(
                    title: _proxyTitle(m.body) ?? context.l10n.sandboxService,
                    service: deps.service,
                    page: _proxyPathIn(m.body) ?? '',
                  ),
                ),
              ),
            if (hasText && widget.linkPreviews)
              pad(LinkPreviewCard(service: widget.dependencies?.service, text: m.body, color: fg)),
            pad(_reactionChips(m, fg)),
            // The time sits on a line of its own under the content, drawn over this space: the bubble is as wide as its
            // content (at least wide enough for the time), never as wide as the room allows.
            if (lineStamp)
              flat
                  ? SizedBox(height: 20, width: stampReserve + (withPhoto ? 16 : 0))
                  : pad(SizedBox(height: 16, width: stampReserve)),
          ],
        ),
            if (lineStamp)
              Positioned(
                left: bodyDir == TextDirection.rtl ? (withPhoto ? (flat ? 8 : 11) : 0) : null,
                right: bodyDir == TextDirection.ltr ? (withPhoto ? (flat ? 8 : 11) : 0) : null,
                bottom: flat ? 0 : (withPhoto ? 5 : 1),
                child: stamp(onPhoto: false),
              ),
          ],
        ),
      ),
    );
    // Beside someone else's bubble in a group: their picture, at the foot of their run.
    final showAvatar = boxed && !mine && !direct;
    Widget? avatar;
    if (sender.agent && widget.plainAgents && flat) {
      avatar = null;
    } else if (sender.agent) {
      avatar = SizedBox(
        width: flat ? 32 : 36,
        child: (flat ? joinedBelow : continued)
            ? null
            : _tappableFace(m, BotAvatar(
                bot:
                    _agentBotOf(m) ??
                    Bot(
                      id: _agentPrefsId(m),
                      ownerId: '',
                      accountId: m.senderId,
                      name: sender.name,
                      vmType: '',
                      status: '',
                      avatar: _avatarOf(m),
                    ),
                radius: flat ? 16 : 15,
              )),
      );
    } else if (showAvatar) {
      avatar = SizedBox(
        width: 32,
        child: joinedBelow
            ? null
            : Builder(
                builder: (context) {
                  final faceSize = flat ? 32.0 : 30.0;
                  final corners = flat
                      ? BorderRadius.circular(11)
                      : context.avatarBorderRadius(faceSize);
                  final picture =
                      _actions?.avatarOf(m) ?? Avatars.of(_avatarOf(m));
                  final face = AvatarFace(
                    size: faceSize,
                    borderRadius: corners,
                    foregroundImage: picture,
                    onImageError: picture == null ? null : (_, __) {},
                    backgroundColor: flat
                        ? Colors.transparent
                        : ThemeRoles.wellFill(context),
                    child: flat
                        ? LetterTile(sender.name, size: faceSize)
                        : Icon(
                            AppIcons.person,
                            size: 17,
                            color: ThemeRoles.wellInk(context),
                          ),
                  );
                  return _tappableFace(m, face);
                },
              ),
      );
    }
    final row = Padding(
      padding: EdgeInsets.only(
        top: flat ? ChatMetrics.messageGap : (continued ? 2 : 8),
      ),
      child: Row(
        mainAxisAlignment: mine
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        crossAxisAlignment: sender.agent && !flat
            ? CrossAxisAlignment.start
            : CrossAxisAlignment.end,
        children: [
          if (mine) const SizedBox(width: 32),
          if (!mine && avatar != null) ...[
            avatar,
            SizedBox(width: flat ? 8 : 6),
          ],
          Flexible(
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: bubbleMax),
              child: Column(
                crossAxisAlignment: mine
                    ? CrossAxisAlignment.end
                    : CrossAxisAlignment.start,
                children: [
                  if (sender.agent && !boxed && !flat && !continued)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4, bottom: 3),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Flexible(
                            child: Text(
                              sender.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppText.small,
                                fontWeight: FontWeight.w700,
                                color: scheme.tertiary,
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          MiniTag('AI', scheme.tertiary),
                        ],
                      ),
                    ),
                  Builder(
                    builder: (bubbleCtx) => GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onLongPressStart: (d) => _messageMenu(
                        m,
                        at: d.globalPosition,
                        anchor: bubbleCtx,
                      ),
                      onSecondaryTapDown: (d) => _messageMenu(
                        m,
                        at: d.globalPosition,
                        anchor: bubbleCtx,
                      ),
                      child: bubble,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (!flat) SizedBox(width: mine ? 8 : 12),
        ],
      ),
    );
    // A new day starts with its date on a round pill, as in Telegram.
    if (previous != null && _sameDay(previous.createdAt, m.createdAt)) return row;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [TelegramServicePill(_dayLabel(context, m.createdAt)), row],
    );
  }

  static bool _sameDay(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;

  static String _dayLabel(BuildContext context, DateTime t) {
    final now = DateTime.now();
    if (_sameDay(t, now)) return context.l10n.today;
    if (_sameDay(t, now.subtract(const Duration(days: 1)))) return context.l10n.yesterday;
    final locale = Localizations.localeOf(context).toString();
    try {
      return (t.year == now.year ? DateFormat.MMMMd(locale) : DateFormat.yMMMMd(locale)).format(t);
    } catch (_) {
      return '${t.year}-${t.month.toString().padLeft(2, '0')}-${t.day.toString().padLeft(2, '0')}';
    }
  }

  static String _msgTime(DateTime t) =>
      '${t.hour}:${t.minute.toString().padLeft(2, '0')}';

  /// Caption markdown + AG-UI surface (if the body carries an `agui` fence).
  List<Widget> _agUiBody(
    BuildContext context,
    RoomMessage m,
    AppDependencies? deps,
    Color fg,
  ) {
    try {
      final offered = parseReplies(m.body);
      final parsed = parseAgUiBody(offered.text);
      final out = <Widget>[];
      final surface = parsed.surface;
      if (surface != null && surface.root != null) {
        out.add(
          Padding(
            padding: EdgeInsets.only(
              bottom: parsed.caption.trim().isNotEmpty ? 8 : 0,
            ),
            child: _withActions(
              deps,
              AgUiSurfaceView(
                surface: surface,
                messageId: m.id,
                onReply: widget.onSend == null
                    ? null
                    : (value, {meta}) {
                        widget.onSend!(
                          value,
                          const [],
                          const [],
                          replyTo: m.id,
                        );
                      },
              ),
            ),
          ),
        );
      } else if (parsed.pending) {
        out.add(
          const Padding(
            padding: EdgeInsets.only(bottom: 4),
            child: AgUiSkeleton(),
          ),
        );
      }
      if (parsed.caption.trim().isNotEmpty) {
        out.add(
          RichPostContent(
            parsed.caption,
            headers: deps?.service.authHeaders() ?? const {},
            resolveUrl: deps?.service.resolveContentUrl,
            onLinkTap: deps == null
                ? null
                : (link) => openWorkspaceLink(context, deps.service, link),
          ),
        );
      }
      if (offered.replies.isNotEmpty &&
          m.id == _repliesFor &&
          widget.onSend != null) {
        out.add(
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: AgUiReplyChips(
              key: ValueKey('replies-${m.id}'),
              replies: offered.replies,
              onPick: (reply) => widget.onSend!(
                reply,
                const [],
                const [],
                replyTo: m.id,
              ),
            ),
          ),
        );
      }
      return out;
    } catch (_) {
      // Never let one bad body grey out the whole message list.
      final plain = m.body.replaceAll(RegExp(r'\s+'), ' ').trim();
      if (plain.isEmpty) return const [];
      return [
        Text(plain, style: TextStyle(color: fg, fontSize: AppText.body, height: 1.4)),
      ];
    }
  }

  /// Gives governance cards (approvals, secrets, take-over, suggestions)
  /// the node and this conversation's project.
  Widget _withActions(AppDependencies? deps, Widget child) {
    if (deps == null) return child;
    return AgUiActions(
      invoke: (namespace, action, body) =>
          deps.service.invokeAction(namespace, action, body: body),
      spaceId: widget.spaceId,
      roomId: widget.roomId,
      onOpenTasks: () => showTasksPanel(context, deps),
      // A login card: an app a person needs asks them to sign in, here.
      connectBuilder: (context, props) {
        final card = LoginCard.fromProps({
          ...props,
          if ('${props['space'] ?? ''}'.isEmpty) 'space': widget.spaceId,
        });
        return card == null
            ? const SizedBox.shrink()
            : McpLoginCardView(service: deps.service, card: card);
      },
      child: child,
    );
  }
}

/// A file picked for an in-flight room message. It is uploaded to the space's
/// room as soon as it is picked so the message only references the file id.
class _DraftAttachment {
  _DraftAttachment({
    required this.name,
    required this.mime,
    required this.bytes,
    this.voice = false,
    this.durationMs = 0,
    this.waveform = const [],
  });

  final String name;
  final String mime;
  final Uint8List bytes;

  /// What the chat's store returned for it, once uploaded.
  UploadedFile? file;

  /// Direct voice note → `users.dm_file_upload` voice metadata.
  final bool voice;
  final int durationMs;
  final List<int> waveform;
  bool uploading = false;
  bool uploaded = false;
  String fileId = '';
  String? error;
}

/// Guess a MIME type from a file name extension (mirrors the server-side sniff).
String _mimeFromName(String name) {
  final ext = name.contains('.')
      ? name.substring(name.lastIndexOf('.') + 1).toLowerCase()
      : '';
  switch (ext) {
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'gif':
      return 'image/gif';
    case 'webp':
      return 'image/webp';
    case 'mp4':
      return 'video/mp4';
    case 'webm':
      return 'video/webm';
    case 'mov':
      return 'video/quicktime';
    case 'ogg':
      return 'audio/ogg';
    case 'mp3':
      return 'audio/mpeg';
    case 'm4a':
      return 'audio/mp4';
    case 'aac':
      return 'audio/aac';
    case 'wav':
      return 'audio/wav';
    case 'opus':
      return 'audio/opus';
    case 'pdf':
      return 'application/pdf';
    case 'json':
      return 'application/json';
    case 'html':
    case 'htm':
      return 'text/html';
    case 'md':
      return 'text/markdown';
    case 'txt':
    case 'log':
      return 'text/plain';
    case 'csv':
      return 'text/csv';
    case 'zip':
      return 'application/zip';
    case 'docx':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    case 'xlsx':
      return 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet';
    default:
      return 'application/octet-stream';
  }
}

// _proxyPathIn extracts a gateway proxy path (/v1/proxy/{id}/) from a message
// body, if any.
String? _proxyPathIn(String body) {
  final m = RegExp(r'/v1/proxy/[0-9a-fA-F]{32}/').firstMatch(body);
  return m?.group(0);
}

// _proxyTitle pulls a short title out of a proxy message (the "🔗 **Title**"
// lead), falling back to null.
String? _proxyTitle(String body) {
  final m = RegExp(r'\*\*(.+?)\*\*').firstMatch(body);
  return m?.group(1)?.trim();
}

// _ProxyOpenButton opens the proxied sandbox page. On web the page is opened in
// a new browser tab (reliable); on native platforms it opens the in-app webview.
class _ProxyOpenButton extends StatelessWidget {
  const _ProxyOpenButton({
    required this.title,
    required this.service,
    required this.page,
  });

  final String title;
  final BuddyService service;
  final String page;

  Future<void> _open(BuildContext context) async {
    try {
      await openWorkspacePage(context, service, page, title: title);
    } catch (_) {
      if (context.mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.couldNotOpenPreviewTryAgain,
            ),
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final target = workspacePageTarget(context);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Material(
        color: scheme.primary,
        borderRadius: AppShape.borderRadius(context, 12),
        child: InkWell(
          borderRadius: AppShape.borderRadius(context, 12),
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  switch (target) {
                    WorkspacePageTarget.desk => AppIcons.layoutDashboard,
                    WorkspacePageTarget.screen => AppIcons.externalLink,
                    WorkspacePageTarget.browser => AppIcons.externalLink,
                  },
                  size: 16,
                  color: scheme.onPrimary,
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    switch (target) {
                      WorkspacePageTarget.desk => context.l10n.openOnTheDesk,
                      WorkspacePageTarget.screen => context.l10n.openPage,
                      WorkspacePageTarget.browser => context.l10n.openInBrowser,
                    },
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppText.small,
                      fontWeight: FontWeight.w700,
                      color: scheme.onPrimary,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The conversation could not be read: why, and a way to ask again.
class _MessagesFailed extends StatelessWidget {
  const _MessagesFailed({required this.reason, this.onRetry});

  final String reason;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.cloudOff, size: 36, color: scheme.onSurfaceVariant),
            const SizedBox(height: 14),
            Text(
              context.l10n.messagesCouldNotLoad,
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
            ),
            if (reason.isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                reason,
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
              ),
            ],
            if (onRetry != null) ...[
              const SizedBox(height: 14),
              FilledButton.tonal(onPressed: onRetry, child: Text(context.l10n.tryAgain)),
            ],
          ],
        ),
      ),
    );
  }
}

class _NoMessages extends StatelessWidget {
  const _NoMessages();

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: ThemeRoles.wellFill(context),
                borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
              ),
              child: Icon(
                AppIcons.messagesSquare,
                size: 30,
                color: ThemeRoles.wellInk(context),
              ),
            ),
            const SizedBox(height: 14),
            Text(
              context.l10n.noMessagesYet,
              style: const TextStyle(fontSize: AppText.lead, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 4),
            Text(
              context.l10n.sayHelloOrMentionAnAgent,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Compact "edited · time" affordance; opens the message's earlier wording.
class _EditedLabel extends StatelessWidget {
  const _EditedLabel({required this.time, required this.color, this.onTap});

  final String time;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final label = Text.rich(
      TextSpan(
        children: [
          TextSpan(
            text: context.l10n.edited,
            style: TextStyle(
              fontSize: AppText.small,
              fontWeight: FontWeight.w700,
              color: color,
              decoration: onTap == null ? null : TextDecoration.underline,
              decorationColor: color.withValues(alpha: .5),
            ),
          ),
          TextSpan(
            text: ' · \u202A$time\u202C',
            style: TextStyle(fontSize: AppText.small, color: color),
          ),
        ],
      ),
    );
    if (onTap == null) return label;
    return Tooltip(
      message: context.l10n.viewEditHistory,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 1),
          child: label,
        ),
      ),
    );
  }
}

// _WorkingIndicator shows, below the last message, which agent is working:
// a live sentence of what it is doing ("running in the sandbox…") or the
// answer it is writing as it comes, with how many requests wait after it.
class _WorkingIndicator extends StatefulWidget {
  const _WorkingIndicator({
    required this.agent,
    this.detail = '',
    this.draft = '',
    this.waiting = 0,
    this.task = '',
    this.onOpen,
  });
  final String agent;
  final String detail;

  /// What it was asked to do.
  final String task;

  /// Opens the room's work.
  final VoidCallback? onOpen;

  /// The answer being written, shown as it comes.
  final String draft;

  /// Requests waiting after this one.
  final int waiting;

  @override
  State<_WorkingIndicator> createState() => _WorkingIndicatorState();
}

class _WorkingIndicatorState extends State<_WorkingIndicator>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1300),
  )..repeat();

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// What the room works on, as a card like any other; the answer being
  /// written lies above it, as it comes.
  Widget _card(BuildContext context) {
    final p = context.palette;
    final what = widget.task.trim().split('\n').first.trim();
    final detail = widget.detail.trim();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (widget.draft.trim().isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(6, 10, 6, 0),
            child: _draft(context, widget.draft.trim()),
          ),
        const SizedBox(height: ChatMetrics.messageGap),
        GlassSurface(
          borderRadius: BorderRadius.circular(AppShape.inner),
          onTap: widget.onOpen,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            child: Row(
              children: [
                Icon(AppIcons.clock, size: 20, color: p.onSoft),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        inlineText(
                          context,
                          'Working: ${what.isEmpty ? widget.agent : what}',
                          'در حال کار: ${what.isEmpty ? widget.agent : what}',
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.titleStyle(context),
                      ),
                      Text(
                        [
                          if (what.isNotEmpty) widget.agent,
                          widget.draft.trim().isNotEmpty
                              ? context.l10n.data('writing')
                              : detail.isEmpty
                              ? context.l10n.data('working')
                              : detail,
                          if (widget.waiting > 0)
                            context.l10n.waiting2(widget.waiting),
                        ].join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: AppRow.subtitleStyle(context),
                      ),
                    ],
                  ),
                ),
                if (widget.onOpen != null) const RowArrow(),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// A card still being written is never shown as its JSON.
  Widget _draft(BuildContext context, String draft) {
    final shown = parseAgUiBody(parseReplies(draft).text);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (shown.caption.trim().isNotEmpty)
          Text(
            shown.caption,
            key: const ValueKey('live-draft'),
            style: TextStyle(
              fontSize: AppText.body,
              height: context.flatDesign ? 1.75 : 1.35,
            ),
          ),
        if (shown.pending || shown.surface != null) ...[
          const SizedBox(height: 6),
          const AgUiSkeleton(),
        ],
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (context.flatDesign) return _card(context);
    final scheme = Theme.of(context).colorScheme;
    final draft = widget.draft.trim();
    final detail = draft.isNotEmpty
        ? context.l10n.data('writing')
        : widget.detail.trim().isEmpty
        ? context.l10n.data('working')
        : widget.detail.trim();
    final muted = TextStyle(
      fontSize: AppText.small,
      fontStyle: FontStyle.italic,
      color: scheme.onSurfaceVariant,
    );
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: Container(
        constraints: const BoxConstraints(maxWidth: 560),
        margin: const EdgeInsetsDirectional.only(top: 10, start: 38),
        padding: const EdgeInsets.symmetric(vertical: 2),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  widget.agent,
                  style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                ),
                const SizedBox(width: 8),
                _WorkingDots(controller: _controller, color: scheme.primary),
                if (widget.waiting > 0) ...[
                  const SizedBox(width: 8),
                  Text(context.l10n.waiting2(widget.waiting), style: muted),
                ],
              ],
            ),
            if (draft.isNotEmpty) ...[
              const SizedBox(height: 4),
              _draft(context, draft),
            ],
          ],
        ),
      ),
    );
  }
}

// _WorkingDots is the minimal animated part: three dots pulsing in sequence.
class _WorkingDots extends StatelessWidget {
  const _WorkingDots({required this.controller, required this.color});
  final AnimationController controller;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) => SizedBox(
        width: 22,
        height: 12,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.spaceEvenly,
          children: List.generate(3, (i) {
            // Staggered phase so the dots pulse left-to-right.
            final t = (controller.value * 3 + (2 - i)) % 1.0;
            final opacity = 0.2 + 0.8 * (0.5 - 0.5 * math.cos(t * 2 * math.pi));
            return Opacity(
              opacity: opacity.clamp(0.2, 1.0),
              child: Container(
                width: 5,
                height: 5,
                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
              ),
            );
          }),
        ),
      ),
    );
  }
}

// _logTitle derives a short label for an agentic-flow log message so it can be
// rendered as a collapsible section header.
String _logTitle(String body) {
  final first = body.trim().split('\n').first.trim();
  final lower = first.toLowerCase();
  if (first.startsWith('📋')) return appL10n.dispatching;
  if (lower.contains('execution plan') || lower.startsWith('1.')) return appL10n.plan;
  if (first.startsWith('###')) {
    final t = first.replaceAll('#', '').trim();
    return t.isEmpty ? appL10n.agentContribution : t;
  }
  if (first.startsWith('exit=') || lower.contains('error'))
    return appL10n.sandboxOutput;
  return first.length > 48 ? first.substring(0, 48) + '…' : first;
}

// _LogSection renders an agentic-flow log as a collapsible/expandable section
// between conversation messages.
/// The messages, resting on the message bar while there are too few to scroll.
class _ChatList extends ListView {
  _ChatList({
    required this.atEnd,
    super.controller,
    super.cacheExtent,
    super.padding,
    super.children,
  });
  final bool atEnd;

  @override
  List<Widget> buildSlivers(BuildContext context) => [
    for (final sliver in super.buildSlivers(context))
      atEnd ? SliverRestAtEnd(child: sliver) : sliver,
  ];
}

/// Marks an agent beside its name.
class _AiTag extends StatelessWidget {
  const _AiTag();

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: p.soft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        'AI',
        style: TextStyle(
          fontSize: AppText.small,
          height: 1.55,
          fontWeight: FontWeight.w600,
          color: p.onSoft,
        ),
      ),
    );
  }
}

class _LogSection extends StatelessWidget {
  const _LogSection({
    required this.title,
    required this.body,
    required this.expanded,
    required this.onToggle,
    this.dependencies,
  });

  final String title;
  final String body;
  final bool expanded;
  final VoidCallback onToggle;
  final AppDependencies? dependencies;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      margin: const EdgeInsets.only(top: 10),
      decoration: context.surfaceDecoration(
        SurfaceRole.card,
        borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          InkWell(
            onTap: onToggle,
            borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
            child: Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(8, 8, 10, 8),
              child: Row(
                children: [
                  Container(
                    width: 26,
                    height: 26,
                    decoration: BoxDecoration(
                      color: ThemeRoles.wellFill(context),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: Icon(
                      AppIcons.terminal,
                      size: 15,
                      color: ThemeRoles.wellInk(context),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppText.label,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AnimatedRotation(
                    turns: expanded ? .5 : 0,
                    duration: const Duration(milliseconds: 200),
                    child: Icon(
                      AppIcons.chevronDown,
                      size: 20,
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (expanded)
            Container(
              width: double.infinity,
              padding: const EdgeInsets.fromLTRB(10, 4, 10, 10),
              child: body.trim().isEmpty
                  ? Text(
                      context.l10n.noOutput,
                      style: TextStyle(
                        fontSize: AppText.small,
                        color: scheme.onSurfaceVariant,
                      ),
                    )
                  : RichPostContent(
                      body,
                      headers: dependencies?.service.authHeaders() ?? const {},
                      resolveUrl: dependencies?.service.resolveContentUrl,
                    ),
            ),
        ],
      ),
    );
  }
}

class _Panel extends StatelessWidget {
  const _Panel({required this.child, this.flat = false});
  final Widget child;
  final bool flat;
  @override
  Widget build(BuildContext context) => flat
      ? Material(color: context.surfaceColor(SurfaceRole.page), child: child)
      : Container(
          clipBehavior: Clip.antiAlias,
          decoration: context
              .surfaceDecoration(
                SurfaceRole.overlay,
                borderRadius: BorderRadius.circular(30),
              )
              .copyWith(
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: .12),
                blurRadius: 30,
                offset: const Offset(0, 12),
              ),
            ],
          ),
          child: Material(type: MaterialType.transparency, child: child),
        );
}

class _ChatPatternPainter extends CustomPainter {
  const _ChatPatternPainter(this.color, this.room);
  final Color color;
  final String room;
  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(
      Offset.zero & size,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            color.withValues(alpha: .075),
            Colors.transparent,
            color.withValues(alpha: .035),
          ],
        ).createShader(Offset.zero & size),
    );
    final seed = room.codeUnits.fold(29, (a, b) => a * 37 + b);
    final random = math.Random(seed);
    final count = math.max(18, (size.width * size.height / 12500).round());
    for (var i = 0; i < count; i++) {
      final center = Offset(
        size.width * random.nextDouble(),
        size.height * random.nextDouble(),
      );
      final scale = 7 + random.nextDouble() * 15;
      final paint = Paint()
        ..color = color.withValues(alpha: .035 + random.nextDouble() * .055)
        ..style = PaintingStyle.stroke
        ..strokeWidth = .7 + random.nextDouble();
      canvas.save();
      canvas.translate(center.dx, center.dy);
      canvas.rotate(random.nextDouble() * math.pi * 2);
      switch (i % 5) {
        case 0:
          canvas.drawArc(
            Rect.fromCircle(center: Offset.zero, radius: scale),
            0,
            math.pi * 1.45,
            false,
            paint,
          );
          canvas.drawCircle(Offset(scale * .8, scale * .5), 2, paint);
          break;
        case 1:
          canvas.drawLine(
            Offset(-scale, scale * .5),
            Offset(scale, -scale * .5),
            paint,
          );
          for (var x = -1; x <= 1; x++)
            canvas.drawCircle(
              Offset(x * scale * .65, x.isEven ? -2 : 4),
              2.2,
              paint,
            );
          break;
        case 2:
          final path = Path()
            ..moveTo(0, -scale)
            ..lineTo(scale, 0)
            ..lineTo(0, scale)
            ..lineTo(-scale, 0)
            ..close();
          canvas.drawPath(path, paint);
          break;
        case 3:
          for (var bar = 0; bar < 3; bar++)
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(
                  -scale + bar * scale * .7,
                  -scale * (.3 + random.nextDouble() * .5),
                  scale * .25,
                  scale * (1 + random.nextDouble()),
                ),
                const Radius.circular(2),
              ),
              paint,
            );
          break;
        default:
          canvas.drawCircle(Offset.zero, scale, paint);
          canvas.drawCircle(Offset.zero, scale * .35, paint);
          break;
      }
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(covariant _ChatPatternPainter old) =>
      old.color != color || old.room != room;
}
