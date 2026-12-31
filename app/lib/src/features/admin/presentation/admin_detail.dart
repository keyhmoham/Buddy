import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_text.dart';
import '../data/admin_answers.dart';
import '../domain/admin_call.dart';
import 'admin_action.dart';
import 'admin_sections.dart';

/// What the page of one person and of one project share: a change made on it
/// is seen there, and in the list it was opened from.
mixin AdminDetail<W extends ConsumerStatefulWidget> on ConsumerState<W> {
  /// Reads what the page shows anew.
  void readAgain();

  /// Asks what the change needs and makes it. What was deleted has no page.
  Future<void> act(String namespace, String action, Map<String, dynamic> body) async {
    try {
      final done = await runAdminForm(context, AdminCall(namespace, action, body));
      if (done == null || !mounted) return;
      tell(done.said);
      _refreshList();
      action.endsWith('_delete') ? Navigator.pop(context) : readAgain();
    } catch (error) {
      tell(errorText(error));
    }
  }

  /// People and projects open from several pages of the console: the one that
  /// is under this page reads again.
  void _refreshList() {
    for (final page in adminSections.expand((section) => section.pages)) {
      final answers = adminAnswersProvider(page.calls);
      if (ref.exists(answers)) unawaited(ref.read(answers.notifier).refresh(afterChange: true));
    }
  }
}

/// Stands where an address leads to someone, or something, the node does not
/// have, or does not tell of: then with the [error].
class DetailGone extends StatelessWidget {
  const DetailGone({super.key, this.error, this.onRetry});
  final Object? error;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.surfaceColor(SurfaceRole.page),
    appBar: PageAppBar(
      leading: IconButton(
        tooltip: context.l10n.close,
        onPressed: () => Navigator.pop(context),
        icon: const Icon(AppIcons.close),
      ),
      title: const SizedBox.shrink(),
    ),
    body: error == null
        ? PanelEmpty(
            icon: AppIcons.searchX,
            title: inlineText(context, 'Not on this node any more', 'دیگر در این گره نیست'),
            message: inlineText(context, 'It may have been deleted.', 'شاید حذف شده باشد.'),
          )
        : ListView(
            padding: context.insets(const EdgeInsets.all(16)),
            children: [SettingsError(errorText(error!), onRetry: onRetry)],
          ),
  );
}
