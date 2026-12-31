import 'package:flutter/material.dart';

import '../../../domain/models/bot.dart';
import 'app_frontend_screen.dart';
import 'bot_page.dart';
import 'tool_screen.dart';

/// The app [id] at work, in the space [spaceId] or by itself.
class AppScreen extends StatelessWidget {
  const AppScreen({super.key, required this.id, this.spaceId = '', this.known});
  final String id, spaceId;
  final Bot? known;

  @override
  Widget build(BuildContext context) => BotPage(
    id: id,
    known: known,
    // A tool shows its static or generated frontend, and works in a space.
    builder: (bot) =>
        bot.isUnifiedTool ? ToolScreen(bot: bot, spaceId: spaceId) : AppFrontendScreen(bot: bot, spaceId: spaceId),
  );
}
