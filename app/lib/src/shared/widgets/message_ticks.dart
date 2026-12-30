import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/l10n.dart';
import '../../data/repositories/read_marks.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../domain/models/receipt.dart';

/// The ticks of something the person wrote, the same in every chat and in the
/// chats list: a clock while it is on its way, one tick once it is sent, two
/// once anyone else has seen it.
///
/// It follows the chat's read mark by itself, and is drawn again only when its
/// own answer changes: a chat that is read redraws the ticks that turn, and no
/// message.
class MessageTicks extends ConsumerWidget {
  const MessageTicks(this.receipt, {super.key, required this.color, this.size = 16});

  final Receipt receipt;
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final Receipt(:chat, :place) = receipt;
    final seen =
        receipt.seen ||
        !receipt.sending &&
            chat.isNotEmpty &&
            ref.watch(readMarksProvider.select((marks) => (marks[chat] ?? 0) >= place));
    final (icon, label) = receipt.sending
        ? (AppIcons.clock, context.l10n.sending)
        : seen
        ? (AppIcons.checkCheck, context.l10n.seen)
        : (AppIcons.check, context.l10n.sent);
    return Icon(icon, size: context.iconSize(receipt.sending ? size - 3 : size), color: color, semanticLabel: label);
  }
}
