import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/settings_kit.dart';

/// Shared plumbing for the assistant's panels: JSON helpers, a loader that
/// shows errors in place, and calls that report failures in a snack bar.

List<Map<String, dynamic>> jsonList(dynamic v) => v is List ? [for (final e in v) asJsonMap(e)] : const [];

List<String> jsonStrings(dynamic v) => v is List ? [for (final e in v) '$e'] : const [];

/// Calls an action and reports a failure; null when it failed.
Future<Map<String, dynamic>?> runAction(
  BuildContext context,
  String namespace,
  String action, [
  Map<String, dynamic> body = const {},
  String? done,
]) async {
  try {
    final out = asJsonMap(await context.read(buddyServiceProvider).invokeAction(namespace, action, body: body));
    if (done != null && context.mounted) context.showMessage(done);
    return out;
  } catch (e) {
    if (context.mounted) context.showMessage(errorText(e));
    return null;
  }
}

/// What [read] answers, drawn by [body]: in a page of Settings, or in a panel
/// of its own ([openPanel]).
class LoadedPanel extends ConsumerWidget {
  const LoadedPanel({super.key, required this.title, required this.read, required this.body, this.embedded = false});

  final String title;
  final FutureProvider<Map<String, dynamic>> read;
  final Widget Function(BuildContext context, Map<String, dynamic> data, Future<void> Function() reload) body;

  /// Settings owns the scroll, the title and the refresh gesture.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(read);
    final data = shown.value;
    // What is on screen stays when it cannot be read again.
    Future<void> reload() async {
      ref.invalidate(read);
      try {
        await ref.read(read.future);
      } catch (_) {}
    }

    final content = data != null
        ? body(context, data, reload)
        : shown.hasError
        ? SettingsError(errorText(shown.error!), onRetry: reload)
        : const SettingsLoading();
    if (embedded) return SettingsRefreshHook(onRefresh: reload, child: content);
    return PanelScaffold(
      header: PanelHeader(title: title, onClose: () => Navigator.pop(context)),
      body: RefreshIndicator(
        onRefresh: reload,
        child: SingleChildScrollView(physics: const AlwaysScrollableScrollPhysics(), child: content),
      ),
    );
  }
}

/// Opens a [LoadedPanel] over the page.
Future<void> openPanel(BuildContext context, Widget panel) =>
    showAdaptivePanel<void>(context, panel, maxWidth: 560, maxHeight: 720);
