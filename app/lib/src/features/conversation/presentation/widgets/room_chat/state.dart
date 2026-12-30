part of '../room_chat.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _RoomChatBase extends ConsumerState<RoomChat> implements ChatScrollHost {
  /// Room message ids the caller hid this session (until the parent reloads).
  final Set<String> _hiddenHere = {};

  /// Optimistic reaction emoji by message id (until the next list refresh).
  final Map<String, String> _myReaction = {};

  /// The message whose reply chips are offered (the newest, from an agent).
  String _repliesFor = '';

  late final TextEditingController input = widget.inputController ?? TextEditingController();

  final Set<String> _mentions = {};

  final Map<String, String> _mentionNames = {};

  final List<DraftAttachment> _drafts = [];

  late final ChatScrollController _chatScroll = ChatScrollController(this);

  final Set<String> _expandedLogs = {};

  /// The message last scrolled to ([_reveal]), and how often one was.
  String _revealed = '';

  int _reveals = 0;

  final GlobalKey _revealedKey = GlobalKey();

  bool _sending = false;

  /// Choosing messages to forward or copy together: the ones ticked so far.
  bool _selectMode = false;
  final Set<String> _picked = {};

  /// In-app voice note: recording or stopped-to-preview (Decillion composer).
  VoiceMessageRecorder? _voiceRecorder;

  String? _voicePhase;

  // 'recording' | 'stopped'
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

  /// The room's agent work (runs, live drafts, questions), when the chat
  /// knows its project and room.
  RoomWork? _work;
  RoomPlace? _workPlace;
  ProviderSubscription<RoomWork>? _workHeard;
  ProviderSubscription<AsyncValue<int>>? _routinesHeard;

  /// The message the next one answers, and the message being changed.
  RoomMessage? _replyTo;

  RoomMessage? _editing;

  DateTime _typedAt = DateTime.fromMillisecondsSinceEpoch(0);

  final FocusNode _inputFocus = FocusNode();

  final GlobalKey _composerKey = GlobalKey();

  bool _kbOpen = false;

  double _composerH = 0;

  /// Whether the newest message is on screen, or nearly.
  bool get _atEnd {
    if (!_chatScroll.hasClients) return false;
    final at = _chatScroll.position;
    return at.hasContentDimensions && at.maxScrollExtent - at.pixels < 160;
  }

  void _tellRead();
  RoomChatActions? get _actions;
  void _typed(String _);
  void _toggleBotKeyboard();
  bool get _busy;
  Future<void> _stopWork();
  Future<void> _answer(AgentQuestion q, String answer);
  Future<void> _runAgain(WorkEntry failed);
  void _pickCommand(PromptCommand c);
  void _toggleLog(String id);
  void _pickMention([BuildContext? anchor]);
  void _removeMention(String id);
  Future<void> _openDesigner();
  Future<void> _sendOptions();
  Future<void> _submit(String value);
  RoomMessage? _byId(String id);
  Future<void> _messageMenu(RoomMessage m, {Offset? at, BuildContext? anchor});
  Widget _reactionChips(RoomMessage m, Color fg);
  String _avatarOf(RoomMessage m);
  String _agentPrefsId(RoomMessage m);
  Widget _tappableFace(RoomMessage m, Widget face);
  Bot? _agentBotOf(RoomMessage m);
  bool _isMine(RoomMessage m);
  ({String name, bool agent}) _senderOf(RoomMessage m);
  void _showAttachSheet([BuildContext? anchor]);
  Future<void> _uploadDraft(DraftAttachment draft);
  bool get _canRecordVoice;
  Future<void> _startVoiceMessage();
  Future<void> _stopVoiceForPreview();
  Future<void> _cancelVoiceMessage();
  Future<void> _sendVoiceMessage();
  Widget _draftChip(DraftAttachment d);
  bool _roomToolsFit(double width);
  List<Widget> _roomTools({required bool compact});
  void _dictated(String text);
  Widget _chatBubble(BuildContext context, RoomMessage m, {RoomMessage? previous, RoomMessage? next});
  Widget _selectable(RoomMessage m, Widget row);
  Widget _selectionBar();
}
