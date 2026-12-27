import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../theme/style_context.dart';
import '../tokens/app_colors.dart';
import '../tokens/app_icons.dart';
import 'app_inputs.dart';

/// A password entry with a generator, a copy button and a strength meter.
class AppPasswordField extends StatefulWidget {
  const AppPasswordField({super.key, required this.controller, this.label = 'New password'});
  final TextEditingController controller;
  final String label;

  @override
  State<AppPasswordField> createState() => _AppPasswordFieldState();
}

class _AppPasswordFieldState extends State<AppPasswordField> {
  bool obscure = true;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_changed);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_changed);
    super.dispose();
  }

  void _changed() => setState(() {});

  void _generate() {
    const chars = 'abcdefghijkmnopqrstuvwxyzABCDEFGHJKLMNPQRSTUVWXYZ23456789-_!@#%';
    final random = math.Random.secure();
    widget.controller.text = List.generate(18, (_) => chars[random.nextInt(chars.length)]).join();
    setState(() => obscure = false);
  }

  static (double, String, Color) strength(String value, [BuildContext? context]) {
    var score = 0;
    if (value.length >= 8) score++;
    if (value.length >= 12) score++;
    if (value.length >= 16) score++;
    if (RegExp(r'[A-Z]').hasMatch(value) && RegExp(r'[a-z]').hasMatch(value)) {
      score++;
    }
    if (RegExp(r'[0-9]').hasMatch(value)) score++;
    if (RegExp(r'[^A-Za-z0-9]').hasMatch(value)) score++;
    if (value.isEmpty) {
      return (0, appL10n.data('Enter or generate a password'), context == null ? Colors.grey : context.palette.muted);
    }
    if (value.length < 8) {
      return (.15, appL10n.data('Too short'), context != null ? AppColors.dangerOf(context) : AppColors.danger);
    }
    if (score <= 3) {
      return (.45, appL10n.data('Fair'), context != null ? AppColors.warningOf(context) : AppColors.warning);
    }
    if (score <= 4) {
      return (.7, appL10n.data('Good'), context != null ? AppColors.cyanOf(context) : AppColors.cyan);
    }
    return (1, appL10n.data('Strong'), context != null ? AppColors.successOf(context) : AppColors.success);
  }

  @override
  Widget build(BuildContext context) {
    final (value, label, color) = strength(widget.controller.text, context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextFormField(
          controller: widget.controller,
          obscureText: obscure,
          autofillHints: const [AutofillHints.newPassword],
          validator: (v) => (v ?? '').length < 8 ? context.l10n.useAtLeast8Characters : null,
          decoration: InputDecoration(
            labelText: widget.label,
            prefixIcon: const Icon(AppIcons.lock),
            suffixIcon: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: obscure ? context.l10n.showLabel : context.l10n.hideLabel,
                  onPressed: () => setState(() => obscure = !obscure),
                  icon: Icon(obscure ? AppIcons.eye : AppIcons.eyeOff),
                ),
                IconButton(
                  tooltip: context.l10n.copy,
                  onPressed: widget.controller.text.isEmpty
                      ? null
                      : () => Clipboard.setData(ClipboardData(text: widget.controller.text)),
                  icon: const Icon(AppIcons.copy),
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: context.space(10)),
        AppMeter(value: value, color: color, height: 6),
        SizedBox(height: context.space(6)),
        Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(fontSize: context.text.small, color: color, fontWeight: context.weight(700)),
              ),
            ),
            TextButton.icon(
              onPressed: _generate,
              icon: Icon(AppIcons.spark, size: context.iconSize(18)),
              label: Text(context.l10n.generateStrongPassword),
            ),
          ],
        ),
      ],
    );
  }
}
