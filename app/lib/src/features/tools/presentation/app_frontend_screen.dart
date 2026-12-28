import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../elpian/elpian.dart';
import '../../../shared/elpian/app_bridge.dart';
import '../../../shared/elpian/app_frontend_theme.dart';
import '../data/tool_reads.dart';

/// Full-screen sandbox that runs an app's elpian frontend inside the
/// client. The frontend talks to its wasm backend through the user-signed
/// host bridge (message.ask / message.send). When [spaceId] is provided the
/// shared per-space sandbox bridge (sandbox.exec, sandbox.upload, …) is also
/// exposed so sandbox tooling (e.g. the file explorer) can drive the docker
/// sandbox. The app's color system is injected as a stylesheet so the frontend
/// follows the host theme.
class AppFrontendScreen extends ConsumerWidget {
  const AppFrontendScreen({super.key, required this.bot, this.spaceId = ''});
  final Bot bot;
  final String spaceId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frontend = appFrontendProvider(bot.id);
    final read = ref.watch(frontend);
    final version = read.value?.version;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(version == null ? bot.name : '${bot.name} v$version'),
        actions: [
          if (read.hasValue)
            IconButton(
              tooltip: appL10n.data('Reload app'),
              icon: const Icon(AppIcons.refreshCw),
              onPressed: () => ref.invalidate(frontend),
            ),
        ],
      ),
      body: read.isLoading
          ? const SkeletonPage()
          : read.hasError
          ? _failed(context, read.error!, () => ref.invalidate(frontend))
          : _program(context, ref, read.requireValue.source),
    );
  }

  Widget _failed(BuildContext context, Object error, VoidCallback again) => Center(
    child: Padding(
      padding: context.insets(const EdgeInsets.all(24)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(AppIcons.circleAlert, size: context.iconSize(44), color: AppColors.dangerOf(context)),
          SizedBox(height: context.space(12)),
          Text(appL10n.data('Could not load the app'), style: TextStyle(fontWeight: context.weight(700))),
          SizedBox(height: context.space(6)),
          Text(
            errorText(error),
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.small),
          ),
          SizedBox(height: context.space(16)),
          FilledButton(onPressed: again, child: Text(appL10n.data('Retry'))),
        ],
      ),
    ),
  );

  Widget _program(BuildContext context, WidgetRef ref, String source) {
    if (source.isEmpty) return Center(child: Text(appL10n.data('This app has no screen.')));
    final bridge = AppHostBridge(
      ref.read(buddyServiceProvider),
      botId: bot.id,
      userId: ref.read(sessionProvider).session?.accountId ?? '',
      spaceId: spaceId,
    );
    return ElpianVmWidget.fromCode(
      machineId: 'app-${bot.id}',
      code: source,
      runtime: ElpianRuntime.quickJs,
      stylesheet: AppFrontendTheme.stylesheet(Theme.of(context)),
      hostHandlers: bridge.buildHostHandlers(),
      onUpdateApp: (data) {
        debugPrint('app updateApp: $data');
      },
    );
  }
}
