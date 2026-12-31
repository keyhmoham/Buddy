import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/l10n/inline_text.dart';
import '../../data/providers.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/panel_empty.dart';
import '../../design/widgets/skeleton.dart';
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';

/// Stands at an address that leads nowhere, with the way back to the app.
class NotFoundPage extends StatelessWidget {
  const NotFoundPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: context.surfaceColor(SurfaceRole.page),
    body: SafeArea(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            PanelEmpty(
              icon: AppIcons.searchX,
              title: inlineText(context, 'This page is not here', 'این صفحه پیدا نشد'),
              message: inlineText(context, 'The link may be old or not complete.', 'شاید پیوند قدیمی یا ناقص باشد.'),
            ),
            SizedBox(height: context.space(16)),
            WideButton(
              label: inlineText(context, 'Go home', 'برو به خانه'),
              onPressed: () => AppRoutes.current.go(context, AppPaths.home),
            ),
          ],
        ),
      ),
    ),
  );
}

/// Whether the node says that this account administers it. The session knows
/// it only once the person's own record has come.
final _adminProvider = FutureProvider.autoDispose<bool>((ref) {
  ref.watch(accountIdProvider);
  return ref.watch(tootiServiceProvider).fetchIsAdmin();
});

/// [child] for the people who administer the node; for the others there is no
/// such page.
class AdminOnly extends ConsumerWidget {
  const AdminOnly({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (ref.watch(sessionProvider.select((s) => s.isAdmin))) return child;
    final read = ref.watch(_adminProvider);
    if (read.isLoading) return const Scaffold(body: SafeArea(child: SkeletonPage()));
    return read.value ?? false ? child : const NotFoundPage();
  }
}
