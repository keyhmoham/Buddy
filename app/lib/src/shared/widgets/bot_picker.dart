import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import '../../design/widgets/app_menu.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import '../../domain/models/bot.dart';
import 'bot_avatar.dart';

/// Lists [bots] under [title] and resolves to the one tapped, or null. Those
/// in [chosen] have a tick.
Future<Bot?> pickBot(
  BuildContext context, {
  required String title,
  required List<Bot> bots,
  Set<String> chosen = const {},
  BuildContext? anchor,
}) => showAppPicker<Bot>(
  context: context,
  anchor: anchor,
  builder: (context) => SingleChildScrollView(
    padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 16)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SheetTitle(title),
        ListCard(
          children: [
            for (final b in bots)
              AppRow(
                title: b.name,
                leading: BotAvatar(bot: b, size: 40),
                end: chosen.contains(b.id) ? const RowTick(on: true) : null,
                onTap: () => Navigator.pop(context, b),
              ),
          ],
        ),
      ],
    ),
  ),
);
