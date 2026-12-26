import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/l10n/when.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/theme/liquid_glass_style.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../domain/models/bot.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/liquid_glass.dart';
import '../../messengers/presentation/row_avatar.dart';
import '../../../core/l10n/inline_text.dart';
import '../../../shared/widgets/chat_avatar.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../design/widgets/row_parts.dart';
import 'chat_list_entries.dart';
import '../../../shared/rich_text/rich_post_preview.dart';

/// One project in the chat list. Tap, long-press, or right-click spreads its
/// rooms underneath, the way a Telegram forum shows its topics in the list.
class SpaceChatTile extends StatelessWidget {
  const SpaceChatTile({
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
        leading: ChatAvatar(
          chat: space.latest,
          radius: AppMetrics.avatar / 2,
          asSpace: true,
        ),
        mark: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (ThemeChrome.isKashi(context))
              _TypeTag(
                space.rooms.length > 1
                    ? context.l10n.roomsTag(space.rooms.length)
                    : context.l10n.data('ROOM'),
              ),
            Semantics(
              label: expanded ? context.l10n.hideRooms : context.l10n.showRooms,
              child: AnimatedRotation(
                duration: const Duration(milliseconds: 220),
                turns: expanded ? .5 : 0,
                child: Icon(
                  AppIcons.chevronDown,
                  size: 16,
                  color: context.palette.muted,
                ),
              ),
            ),
          ],
        ),
        subtitle: ChatListStatus(
          text: _preview,
          working: space.working,
          typing: space.typing,
        ),
        end: RowEnd(
          time: whenOf(context, space.updatedAt),
          count: space.unread,
          marks: _RowMarks(pinned: space.pinnedAt != null),
        ),
      ),
    );
  }
}

/// What stands before a chat's time: muted, pinned.
class _RowMarks extends StatelessWidget {
  const _RowMarks({this.muted = false, this.pinned = false});
  final bool muted, pinned;

  @override
  Widget build(BuildContext context) {
    Widget mark(IconData icon, String label) => Padding(
      padding: const EdgeInsetsDirectional.only(end: 4),
      child: Semantics(
        label: label,
        child: Icon(icon, size: 14, color: context.palette.muted),
      ),
    );
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (muted)
          mark(AppIcons.bellOff, inlineText(context, 'Muted', 'بی‌صدا')),
        if (pinned) mark(AppIcons.pin, context.l10n.pinned),
      ],
    );
  }
}

/// The rooms of an expanded space, drawn under it like forum topics.
class SpaceRooms extends StatelessWidget {
  const SpaceRooms({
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
      padding: const EdgeInsetsDirectional.only(start: 34, bottom: 4),
      child: DecoratedBox(
        decoration: BoxDecoration(
          border: BorderDirectional(
            start: BorderSide(color: context.palette.outline),
          ),
        ),
        child: Padding(
          padding: const EdgeInsetsDirectional.only(start: 4),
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

  /// Drawn inside a [ChatGroup] card: no unread wash, the badge and time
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
    final size = topic ? 36.0 : AppMetrics.avatar;
    final agentRow =
        chat.direct && !chat.isBuddy && (chat.peer?.isAgent ?? false);
    return GestureDetector(
      behavior: HitTestBehavior.deferToChild,
      onLongPressStart: (d) => onMenu(d.globalPosition, context),
      onSecondaryTapDown: (d) => onMenu(d.globalPosition, context),
      child: AppRow(
        onTap: onTap,
        title: chat.title,
        minHeight: topic ? 56 : AppMetrics.row,
        leading: WithNetwork(
          network: chat.isBridged ? chat.network : '',
          size: size,
          child: ChatAvatar(chat: chat, radius: size / 2, agent: agent),
        ),
        mark: chat.blocked
            ? Semantics(
                label: context.l10n.blocked,
                child: Icon(
                  AppIcons.blocked,
                  size: 14,
                  color: context.palette.muted,
                ),
              )
            : agentRow && ThemeChrome.isKashi(context)
            ? const _TypeTag('AGENT')
            : null,
        subtitle: ChatListStatus(
          text: _chatPreview(chat, me),
          working: chat.working,
          typing: chat.typing,
        ),
        end: RowEnd(
          time: whenOf(context, chat.updatedAt),
          count: chat.unread,
          marks: _RowMarks(muted: chat.muted, pinned: chat.pinned),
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

/// Kashi kind label (AGENT, ROOM): neutral mono caps on a sunken pill.
class _TypeTag extends StatelessWidget {
  const _TypeTag(this.text);
  final String text;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        context.l10n.data(text),
        style: ThemeChrome.numeric(context).copyWith(
          fontSize: AppText.small,
          letterSpacing: .8,
          fontWeight: FontWeight.w500,
          color: scheme.onSurfaceVariant,
        ),
      ),
    );
  }
}

/// The card the chat rows stand on.
BoxDecoration groupCardDecoration(BuildContext context) =>
    context.surfaceDecoration(
      SurfaceRole.card,
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
    );

/// A chats card is many screens tall: its glass light is laid out over this
/// height, as on the app's other glass surfaces, instead of being stretched
/// over the whole card where it can't be seen.
const double _cardSheenExtent = 240;

/// The card of rows of the liquid-glass packs; every other pack uses a lazily
/// built [DecoratedSliver] instead.
class ChatGroup extends StatelessWidget {
  const ChatGroup({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(AppShape.innerOf(context));
    final rows = Column(
      children: [
        for (final (i, row) in children.indexed) ...[
          if (i > 0) const RowLine(),
          row,
        ],
      ],
    );
    if (LiquidGlassStyle.enabled(context)) {
      return LiquidGlass(
        shape: RoundedRectangleBorder(borderRadius: radius),
        sheenExtent: _cardSheenExtent,
        child: ClipRRect(borderRadius: radius, child: rows),
      );
    }
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: groupCardDecoration(context),
      child: rows,
    );
  }
}
