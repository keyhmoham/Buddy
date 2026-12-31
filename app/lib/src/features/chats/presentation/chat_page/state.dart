part of '../chat_page.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _ChatPageBase extends ConsumerState<ChatPage> {
  late final TextEditingController? _draft = widget.initialDraft.isEmpty
      ? null
      : TextEditingController(text: widget.initialDraft);

  /// The chat as it is shown, and what the person can do in it.
  late final _provider = conversationProvider((chat: widget.chat, thread: null));
  Conversation get _talk => ref.read(_provider);
  ConversationNotifier get _does => ref.read(_provider.notifier);

  late final DeskController _desk = DeskController(ref.read(deskApiProvider), live: ref.read(liveProvider));

  /// The chat or its desk, and the library over them. It starts on the agents,
  /// the first tab of a direct chat.
  final _parts = ChatParts(tab: 1);

  /// 0 = Desk, 1 = Chat (same order as space mobile tabs).
  int get _surface => _parts.surface == ChatSurface.desk ? 0 : 1;

  /// Desktop: the desk is a pane beside the chat, so the Desk/Chat tabs hide.
  bool _deskBeside = false;

  /// Work and Routines for the collapsing header, filled by [RoomChat].
  final _roomChrome = RoomChatChrome();

  LiveVoiceController? _voice;

  /// The desk has something on it (an app's window, a pin, a drawing). Until then a chat is only the chat: no Desk tab,
  /// no desk pane. They appear as soon as the desk's own poll sees the first thing, and go when the last one is removed.
  bool _hasDesk = false;

  /// The chat keeps its state (scroll, draft) when the desk appears and it moves into a split pane or a tab.
  final _chatKey = GlobalKey(debugLabel: 'direct-chat-body');

  ChatSummary get chat => _talk.chat;

  bool get _showDualTabs;
  void _hideDesk();
  void _hint(String text);
  Future<void> _togglePin();
  Future<void> _clear();
  Future<void> _toggleBlock();
  void _selectSurface(int value);
}
