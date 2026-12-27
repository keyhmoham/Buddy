import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/settings_kit.dart';

/// Shared plumbing for the assistant's panels: JSON helpers, a loader that
/// shows errors in place, and calls that report failures in a snack bar.


List<Map<String, dynamic>> jsonList(dynamic v) =>
    v is List ? [for (final e in v) asJsonMap(e)] : const [];

List<String> jsonStrings(dynamic v) =>
    v is List ? [for (final e in v) '$e'] : const [];

/// A node error without its transport prefix.
String errorText(Object e) {
  final text = '$e';
  final i = text.indexOf(': ');
  return i > 0 && i < 40 ? text.substring(i + 2) : text;
}

/// Calls an action and reports a failure; null when it failed.
Future<Map<String, dynamic>?> runAction(
  BuildContext context,
  String namespace,
  String action, [
  Map<String, dynamic> body = const {},
  String? done,
]) async {
  try {
    final out = asJsonMap(
      await context.read(buddyServiceProvider).invokeAction(namespace, action, body: body),
    );
    if (done != null && context.mounted) context.showMessage(done);
    return out;
  } catch (e) {
    if (context.mounted) context.showMessage(errorText(e));
    return null;
  }
}

/// A panel with a title bar, a refresh action and a body made of what [read]
/// answers.
class LoadedPanel extends ConsumerWidget {
  const LoadedPanel({
    super.key,
    required this.title,
    required this.read,
    required this.body,
    this.maxWidth = 760,
    this.embedded = false,
  });

  final String title;
  final FutureProvider<Map<String, dynamic>> read;
  final Widget Function(
    BuildContext context,
    Map<String, dynamic> data,
    Future<void> Function() reload,
  )
  body;
  final double maxWidth;

  /// Settings hosts the body in its own scroll, without this panel's scaffold.
  final bool embedded;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scheme = Theme.of(context).colorScheme;
    final shown = ref.watch(read);
    final data = shown.value;
    final error = shown.hasError ? errorText(shown.error!) : '';
    // What is on screen stays when it cannot be read again.
    Future<void> reload() async {
      ref.invalidate(read);
      try {
        await ref.read(read.future);
      } catch (_) {}
    }

    if (embedded) {
      // Settings owns the scroll and the refresh gesture.
      return SettingsRefreshHook(
        onRefresh: reload,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (error.isNotEmpty && data == null)
              SettingsError(error, onRetry: reload)
            else if (data == null)
              const SettingsLoading()
            else
              body(context, data, reload),
          ],
        ),
      );
    }
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PageAppBar(
        title: Text(title),
        actions: [
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: reload,
            icon: const Icon(AppIcons.refreshCw),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: error.isNotEmpty && data == null
              ? Padding(
                  padding: context.insets(const EdgeInsets.all(24)),
                  child: Text(error, style: TextStyle(color: scheme.error)),
                )
              : data == null
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: reload,
                  child: body(context, data, reload),
                ),
        ),
      ),
    );
  }
}

/// A titled group in a panel.
class PanelSection extends StatelessWidget {
  const PanelSection({
    super.key,
    required this.title,
    this.subtitle,
    required this.children,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 16, 16, 4)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            title,
            style: TextStyle(fontWeight: context.weight(700), fontSize: context.text.body),
          ),
          if (subtitle != null)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 2)),
              child: Text(
                subtitle!,
                style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
              ),
            ),
          SizedBox(height: context.space(8)),
          ...children,
        ],
      ),
    );
  }
}

/// Asks for one line of text; null when cancelled.
Future<String?> askText(
  BuildContext context,
  String title, {
  String hint = '',
  String initial = '',
  bool obscure = false,
  int lines = 1,
}) {
  final controller = TextEditingController(text: initial);
  return showAppDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
        controller: controller,
        autofocus: true,
        obscureText: obscure,
        minLines: lines,
        maxLines: obscure ? 1 : lines,
        decoration: InputDecoration(hintText: hint),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, controller.text),
          child: Text(appL10n.data('OK')),
        ),
      ],
    ),
  ).whenComplete(controller.dispose);
}

/// Opens a full-screen panel.
Future<void> openPanel(BuildContext context, Widget panel) =>
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => panel));
