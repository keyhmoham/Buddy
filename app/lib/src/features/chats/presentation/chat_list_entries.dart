import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/receipt.dart';
import '../../messengers/presentation/network_badges.dart';

/// Expo Home segments: All | Rooms | Personal (saved/Decillion excluded).
enum ChatFilter { all, personal, rooms, messengers }

/// A direct chat, or one project folded down to a single list row.
abstract class ChatEntry {
  DateTime? get pinnedAt;
  DateTime? get updatedAt;

  /// Names this row across rebuilds (its widget key, and its place in the row cache).
  String get cacheKey;
}

/// What the list shows, worked out once per change of its inputs.
class Derived {
  const Derived({
    required this.chats,
    required this.shown,
    required this.unreadAll,
    required this.unreadPersonal,
    required this.unreadRooms,
    required this.counts,
    required this.badges,
    required this.hasMessengers,
    required this.noChatItems,
  });

  final List<ChatSummary> chats;
  final List<ChatEntry> shown;
  final int unreadAll;
  final int unreadPersonal;
  final int unreadRooms;
  final Map<ChatFilter, int> counts;
  final List<NetworkBadge> badges;
  final bool hasMessengers;

  /// No chat of any kind (the Tooti home chat aside): no direct chat, no space, no messenger room.
  final bool noChatItems;
}

class DirectEntry extends ChatEntry {
  DirectEntry(this.chat);
  final ChatSummary chat;

  @override
  String get cacheKey => chat.key;
  @override
  DateTime? get pinnedAt => chat.pinnedAt;
  @override
  DateTime? get updatedAt => chat.updatedAt;
}

class SpaceEntry extends ChatEntry {
  SpaceEntry(this.spaceId);
  final String spaceId;
  final List<ChatSummary> rooms = [];

  String get name {
    for (final room in rooms) {
      if (room.spaceName.isNotEmpty) return room.spaceName;
    }
    return appL10n.space;
  }

  @override
  String get cacheKey => 'space:$spaceId';

  int get unread => rooms.fold(0, (sum, room) => sum + room.unread);
  bool get working => rooms.any((room) => room.working);

  /// Nothing in it can be heard.
  bool get muted => rooms.every((room) => room.muted);
  bool get typing => rooms.any((room) => room.typing);

  @override
  DateTime? get pinnedAt {
    DateTime? best;
    for (final room in rooms) {
      final pinned = room.pinnedAt;
      if (pinned != null && (best == null || pinned.isAfter(best))) {
        best = pinned;
      }
    }
    return best;
  }

  @override
  DateTime? get updatedAt {
    DateTime? best;
    for (final room in rooms) {
      final at = room.updatedAt;
      if (at != null && (best == null || at.isAfter(best))) best = at;
    }
    return best;
  }

  /// Whether the last message of [latest] was seen, when the person wrote it.
  Receipt? get lastReceipt => latest.lastReceipt;

  /// The room whose latest message represents the space while it is folded.
  ChatSummary get latest {
    var best = rooms.first;
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    var bestAt = best.updatedAt ?? epoch;
    for (final room in rooms.skip(1)) {
      final at = room.updatedAt ?? epoch;
      if (at.isAfter(bestAt)) {
        best = room;
        bestAt = at;
      }
    }
    return best;
  }

  /// Pinned rooms first, then the ones that spoke most recently.
  List<ChatSummary> get orderedRooms {
    final copy = [...rooms];
    final epoch = DateTime.fromMillisecondsSinceEpoch(0);
    copy.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      final by = (b.updatedAt ?? epoch).compareTo(a.updatedAt ?? epoch);
      return by != 0 ? by : a.roomId.compareTo(b.roomId);
    });
    return copy;
  }
}

/// The line under a chat's name: what goes on in it now, or its last message.
class ChatListStatus extends StatelessWidget {
  const ChatListStatus({super.key, required this.text, required this.working, required this.typing});
  final String text;
  final bool working, typing;

  @override
  Widget build(BuildContext context) {
    final style = AppRow.subtitleStyle(context);
    if (working || typing) {
      return Text(
        working ? inlineText(context, 'Working…', 'در حال کار…') : context.l10n.typing2,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: style.copyWith(color: context.palette.accentText),
      );
    }
    return Text(
      text,
      // An English message is cut at its own end, not at its start.
      textDirection: scriptDirectionOf(text),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}
