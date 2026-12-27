import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/skeleton.dart';
import '../../assistant/presentation/assistant_common.dart';
import 'admin_widgets.dart';

class Padded extends StatelessWidget {
  const Padded(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gutter = context.space(
      MediaQuery.sizeOf(context).width < 600 ? 16 : 28,
    );
    return ListView(
      padding: EdgeInsets.fromLTRB(
        gutter,
        context.space(8),
        gutter,
        context.space(48),
      ),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 820),
          child: child,
        ),
      ],
    );
  }
}

/// A settings form: filled with what the node has, saved with one action.
abstract class AdminSettingsForm extends ConsumerStatefulWidget {
  const AdminSettingsForm({super.key});
}

abstract class AdminSettingsFormState<T extends AdminSettingsForm>
    extends ConsumerState<T> {
  FutureProvider<Map<String, dynamic>> get read;

  /// Puts what the node has in the fields.
  void fill(Map<String, dynamic> data) {}

  @override
  void initState() {
    super.initState();
    ref.listenManual(read, (_, now) {
      if (now case AsyncData(:final value)) fill(value);
    }, fireImmediately: true);
  }

  Future<Map<String, dynamic>?> call(
    String ns,
    String action,
    Map<String, dynamic> body, [
    String? done,
  ]) async {
    final out = await runAction(context, ns, action, body, done);
    if (out != null && mounted) ref.invalidate(read);
    return out;
  }

  Widget body(Map<String, dynamic> data);

  @override
  Widget build(BuildContext context) {
    final shown = ref.watch(read);
    if (shown.error case final error? when !shown.hasValue) {
      return AdminEmptyState(
        context.l10n.couldNotLoad,
        errorText(error),
        icon: AppIcons.cloudOff,
      );
    }
    if (!shown.hasValue) return const SkeletonList(itemCount: 4);
    return body(shown.requireValue);
  }
}

Widget adminField(
  TextEditingController c,
  String label, {
  String? help,
  bool secret = false,
  int lines = 1,
}) => Builder(
  builder: (context) => Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 12)),
    child: TextField(
      controller: c,
      obscureText: secret,
      minLines: secret ? 1 : lines,
      maxLines: secret ? 1 : lines,
      decoration: InputDecoration(
        labelText: label,
        helperText: help,
        alignLabelWithHint: lines > 1,
      ),
    ),
  ),
);

Widget copyable(BuildContext context, String label, String value) {
  final scheme = Theme.of(context).colorScheme;
  final text = value.trim().isEmpty ? '—' : value;
  return Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 10)),
    child: GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
      child: Padding(
        padding: context.insetsDirectional(
          const EdgeInsetsDirectional.fromSTEB(14, 10, 6, 10),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  AdminText(
                    label,
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onSurfaceVariant,
                    ),
                  ),
                  SizedBox(height: context.space(4)),
                  SelectableText(
                    text,
                    style: TextStyle(
                      fontFamily: 'monospace',
                      fontSize: context.text.small,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            if (value.trim().isNotEmpty)
              IconButton(
                tooltip: context.l10n.copy,
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: value));
                  if (!context.mounted) return;
                  context.showMessage(context.l10n.copied);
                },
                icon: Icon(AppIcons.copy, size: context.iconSize(18)),
              ),
          ],
        ),
      ),
    ),
  );
}

List<String> adminList(String text) => text
    .split(RegExp(r'[\s,]+'))
    .map((s) => s.trim())
    .where((s) => s.isNotEmpty)
    .toList();
