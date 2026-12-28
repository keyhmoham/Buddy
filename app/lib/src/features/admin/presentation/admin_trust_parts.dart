import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_text.dart';
import '../../assistant/presentation/assistant_common.dart';

class Padded extends StatelessWidget {
  const Padded(this.child, {super.key});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gutter = context.space(MediaQuery.sizeOf(context).width < 600 ? 16 : 28);
    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, context.space(8), gutter, context.space(48)),
      children: [ConstrainedBox(constraints: const BoxConstraints(maxWidth: 820), child: child)],
    );
  }
}

/// A settings form: filled with what the node has, saved with one action.
abstract class AdminSettingsForm extends ConsumerStatefulWidget {
  const AdminSettingsForm({super.key});
}

abstract class AdminSettingsFormState<T extends AdminSettingsForm> extends ConsumerState<T> {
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

  Future<Map<String, dynamic>?> call(String ns, String action, Map<String, dynamic> body, [String? done]) async {
    final out = await runAction(context, ns, action, body, done);
    if (out != null && mounted) ref.invalidate(read);
    return out;
  }

  Widget body(Map<String, dynamic> data);

  @override
  Widget build(BuildContext context) {
    final shown = ref.watch(read);
    if (shown.error case final error? when !shown.hasValue) {
      return ConsoleEmpty(context.l10n.couldNotLoad, errorText(error), icon: AppIcons.cloudOff);
    }
    if (!shown.hasValue) return const SkeletonList(itemCount: 4);
    return body(shown.requireValue);
  }
}

Widget adminField(TextEditingController c, String label, {String help = '', bool secret = false, int lines = 1}) =>
    Builder(
      builder: (context) => Padding(
        padding: context.insets(const EdgeInsets.only(bottom: 16)),
        child: AppTextField(controller: c, label: label, help: help, obscure: secret, lines: lines),
      ),
    );

Widget copyable(BuildContext context, String label, String value) => Padding(
  padding: context.insets(const EdgeInsets.only(bottom: 16)),
  child: CopyBox(value, label: label),
);

List<String> adminList(String text) =>
    text.split(RegExp(r'[\s,]+')).map((s) => s.trim()).where((s) => s.isNotEmpty).toList();
