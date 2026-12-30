import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/receipt.dart';
import '../../../shared/rich_text/rich_post_preview.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../../shared/widgets/message_ticks.dart';
import '../../messengers/presentation/row_avatar.dart';
import 'chat_list_entries.dart';

/// One project in the chat list. Tap, long-press, or right-click spreads its
/// rooms underneath, the way a Telegram forum shows its topics in the list.
class SpaceChatTile extends StatelessWidget {
  const SpaceChatTile({
    super.key,
    required this.space,
    required this.me,
    required this.expanded,
    required this.onToggle,
    this.dense = false,
  });

  final SpaceEntry space;
  final String me;
  final bool dense;
  final bool expanded;
  final VoidCallback onToggle;

  String get _preview {
    final latest = space.latest;
    final room = latest.roomName.isEmpty ? appL10n.room2 : latest.roomName;
    final preview = _chatPreview(latest, me);
    return preview.isEmpty ? room : '$room · $preview';
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onLongPressStart: (_) => onToggle(),
      onSecondaryTapDown: (_) => onToggle(),
      child: AppRow(
        onTap: onToggle,
        title: space.name,
        leading: ChatAvatar(chat: space.latest, size: context.metrics.avatar, asSpace: true),
        mark: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Semantics(
              label: expanded ? context.l10n.hideRooms : context.l10n.showRooms,
              child: AnimatedRotation(
                duration: context.motion(220),
                turns: expanded ? .5 : 0,
                child: Icon(AppIcons.chevronDown, size: context.iconSize(16), color: context.palette.muted),
              ),
            ),
          ],
        ),
        subtitle: ChatListStatus(text: _preview, working: space.working, typing: space.typing),
        end: RowEnd(
          time: whenOf(context, space.updatedAt),
          count: space.unread,
          marks: _RowMarks(receipt: space.lastReceipt, muted: space.muted, pinned: space.pinnedAt != null),
        ),
      ),
    );
  }
}

/// What stands before a chat's time: muted, pinned, and whether the person's own last message was seen.
class _RowMarks extends StatelessWidget {
  const _RowMarks({this.receipt, this.muted = false, this.pinned = false});
  final Receipt? receipt;
  final bool muted, pinned;

  @override
  Widget build(BuildContext context) {
    Widget mark(IconData icon, String label) => Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 4)),
      child: Semantics(
        label: label,
        child: Icon(icon, size: context.iconSize(14), color: context.palette.muted),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (muted) mark(AppIcons.bellOff, inlineText(context, 'Muted', 'بی‌صدا')),
        if (pinned) mark(AppIcons.pin, context.l10n.pinned),
        if (receipt case final receipt?)
          Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 4)),
            child: MessageTicks(receipt, color: context.palette.accentText),
          ),
      ],
    );
  }
}

/// The rooms of an expanded space, drawn under it like forum topics.
class SpaceRooms extends StatelessWidget {
  const SpaceRooms({
    super.key,
    required this.rooms,
    required this.me,
    required this.dense,
    required this.onOpen,
    required this.onMenu,
    this.agentOf,
  });

  final List<ChatSummary> rooms;
  final String me;
  final bool dense;
  final Bot? Function(ChatSummary chat)? agentOf;
  final ValueChanged<ChatSummary> onOpen;
  final void Function(ChatSummary chat, Offset at, BuildContext anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 34, bottom: 4)),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(start: BorderSide(color: context.palette.outline)),
        ),
        child: Padding(
          padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 4)),
          child: Column(
            children: [
              for (final room in rooms)
                ChatTile(
                  chat: room,
                  me: me,
                  agent: agentOf?.call(room),
                  dense: dense,
                  topic: true,
                  onTap: () => onOpen(room),
                  onMenu: (at, anchor) => onMenu(room, at, anchor),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// How many chat rows have been built (debug builds only), so a test can tell that one chat's
/// update rebuilt one row and not the list.
@visibleForTesting
int debugChatTileBuilds = 0;

class ChatTile extends StatelessWidget {
  const ChatTile({
    super.key,
    required this.chat,
    required this.me,
    required this.onTap,
    required this.onMenu,
    this.agent,
    this.dense = false,
    this.topic = false,
    this.grouped = false,
  });

  final ChatSummary chat;
  final String me;
  final Bot? agent;
  final bool dense;

  /// Drawn inside a list card: no unread wash, the badge and time
  /// carry it.
  final bool grouped;

  /// A room shown under its space, rather than as its own chat.
  final bool topic;
  final VoidCallback onTap;
  final void Function(Offset at, BuildContext anchor) onMenu;

  @override
  Widget build(BuildContext context) {
    assert(() {
      debugChatTileBuilds++;
      return true;
    }());
    final size = topic ? 36.0 : context.metrics.avatar;
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onLongPressStart: (d) => onMenu(d.globalPosition, context),
      onSecondaryTapDown: (d) => onMenu(d.globalPosition, context),
      child: AppRow(
        onTap: onTap,
        title: chat.title,
        minHeight: topic ? 56 : context.metrics.row,
        leading: WithNetwork(
          network: chat.isBridged ? chat.network : '',
          size: size,
          child: ChatAvatar(chat: chat, size: size, agent: agent),
        ),
        mark: chat.blocked
            ? Semantics(
                label: context.l10n.blocked,
                child: Icon(AppIcons.blocked, size: context.iconSize(14), color: context.palette.muted),
              )
            : null,
        subtitle: ChatListStatus(text: _chatPreview(chat, me), working: chat.working, typing: chat.typing),
        end: RowEnd(
          time: whenOf(context, chat.updatedAt),
          count: chat.unread,
          marks: _RowMarks(receipt: chat.lastReceipt, muted: chat.muted, pinned: chat.pinned),
        ),
      ),
    );
  }
}

String _chatPreview(ChatSummary chat, String me) {
  // markupPreview is already fail-soft; keep a local catch so a future
  // regression cannot grey-box the whole chats list (ErrorWidget in a
  // ListView expands into the blank panel under the chrome).
  String body;
  try {
    body = markupPreview(chat.lastBody);
  } catch (_) {
    body = chat.lastBody.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (body.length > 160) body = '${body.substring(0, 160)}…';
  }
  final text = body.isNotEmpty
      ? body
      : chat.lastAttachments > 0
      ? (chat.lastAttachments == 1 || !appL10n.localeName.startsWith('fa')
            ? '📎 ${chat.lastAttachments == 1 ? appL10n.attachment : '${chat.lastAttachments} attachments'}'
            : '📎 ${persianDigits('${chat.lastAttachments}')} پیوست')
      : '';
  if (text.isEmpty) {
    if (chat.isBuddy) return appL10n.notesVoice;
    return chat.direct ? appL10n.sayHello : appL10n.noMessagesYet;
  }
  // Kept apart, so the name and the words each read in their own direction.
  if (chat.lastSenderId == me) return appL10n.youColonText(isolated(text));
  if (!chat.direct && chat.lastSenderName.isNotEmpty) {
    return '${isolated(chat.lastSenderName)}: ${isolated(text)}';
  }
  return text;
}
