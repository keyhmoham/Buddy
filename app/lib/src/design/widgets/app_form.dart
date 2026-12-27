import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/props/shape_props.dart';
import '../theme/style_context.dart';
import 'app_dialog.dart';
import 'app_inputs.dart';
import 'app_sheet.dart';
import 'glass_surface.dart';
import 'page_parts.dart';

/// Shows [form] as a frosted bottom sheet on phones and as a glass dialog
/// elsewhere, and returns what the form pops with.
Future<T?> showAppForm<T>(BuildContext context, Widget form) {
  if (MediaQuery.sizeOf(context).width < 600) {
    return showAppSheet<T>(
      context,
      Padding(
        padding:
            EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
        child: form,
      ),
      isScrollControlled: true,
    );
  }
  return showAppDialog<T>(
    context: context,
    frosted: false,
    builder: (context) => Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      child: GlassSurface(
        overlay: true,
        borderRadius: BorderRadius.circular(context.style(ShapeProps.dialog)),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 580, maxHeight: 780),
          child: form,
        ),
      ),
    ),
  );
}

/// The frame every form in the app shares: its name, the scrolling fields, and
/// the buttons pinned to the bottom.
class AppFormFrame extends StatelessWidget {
  const AppFormFrame({super.key, 
    required this.icon,
    required this.title,
    required this.children,
    required this.submit,
    required this.onSubmit,
    this.subtitle,
    this.destructive = false,
    this.formKey,
  });
  final IconData icon;
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String submit;
  final VoidCallback? onSubmit;
  final bool destructive;
  final GlobalKey<FormState>? formKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Form(
      key: formKey,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Flexible(
          child: SingleChildScrollView(
            padding: context.insets(EdgeInsets.fromLTRB(16, compact ? 0 : 16, 16, 8)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                SheetTitle(title, text: subtitle ?? ''),
                for (var i = 0; i < children.length; i++) ...[
                  if (i > 0) SizedBox(height: context.space(16)),
                  children[i],
                ],
              ],
            ),
          ),
        ),
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 16)),
          child: Row(children: [
            TextButton(
              style: TextButton.styleFrom(minimumSize: const Size(72, 48)),
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel),
            ),
            SizedBox(width: context.space(8)),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(
                  minimumSize: const Size.fromHeight(48),
                  textStyle: Theme.of(
                    context,
                  ).textTheme.labelLarge?.copyWith(fontSize: context.text.body),
                  backgroundColor: destructive ? scheme.error : null,
                  foregroundColor: destructive ? scheme.onError : null,
                ),
                onPressed: onSubmit,
                child:
                    Text(submit, maxLines: 1, overflow: TextOverflow.ellipsis),
              ),
            ),
          ]),
        ),
      ]),
    );
  }
}

/// Asks before an action, with a tick-to-confirm for ones that cannot be
/// undone. Pops `true` when confirmed.
Future<bool> confirmAppAction(
  BuildContext context, {
  required IconData icon,
  required String title,
  required String message,
  required String action,
  bool destructive = false,
}) async =>
    await showAppForm<bool>(
        context,
        _Confirm(
            icon: icon,
            title: title,
            message: message,
            action: action,
            destructive: destructive)) ==
    true;

class _Confirm extends StatefulWidget {
  const _Confirm(
      {required this.icon,
      required this.title,
      required this.message,
      required this.action,
      required this.destructive});
  final IconData icon;
  final String title;
  final String message;
  final String action;
  final bool destructive;
  @override
  State<_Confirm> createState() => _ConfirmState();
}

class _ConfirmState extends State<_Confirm> {
  bool understood = false;
  @override
  Widget build(BuildContext context) => AppFormFrame(
        icon: widget.icon,
        title: widget.title,
        subtitle: widget.message,
        destructive: widget.destructive,
        submit: widget.action,
        onSubmit: widget.destructive && !understood
            ? null
            : () => Navigator.pop(context, true),
        children: [
          if (widget.destructive)
            AppConfirmCheck(
                value: understood,
                onChanged: (v) => setState(() => understood = v),
                label: context.l10n.iUnderstandThisCannotBeUndone),
        ],
      );
}
