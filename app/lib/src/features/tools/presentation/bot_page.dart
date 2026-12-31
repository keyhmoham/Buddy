import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/error_text.dart';
import '../../../data/repositories/my_bots.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';

/// A page about the agent or the app [id], once it is read; at once where the
/// one who opened the page has it ([known]).
class BotPage extends ConsumerWidget {
  const BotPage({super.key, required this.id, this.known, required this.builder});
  final String id;
  final Object? known;
  final Widget Function(Bot bot) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final read = known is Bot ? AsyncData(known! as Bot) : ref.watch(botProvider(id));
    if (read.value case final bot?) return builder(bot);
    return Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      appBar: PageAppBar(title: const SizedBox.shrink()),
      body: read.hasError
          ? Center(child: SettingsError(errorText(read.error!), onRetry: () => ref.invalidate(botProvider(id))))
          : const SkeletonPage(),
    );
  }
}
