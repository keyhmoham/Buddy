import 'package:flutter/material.dart';
import '../../core/l10n/l10n.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_text.dart';
import '../tokens/design_palette.dart';
import '../theme/theme_chrome.dart';

/// Stadium search / filter field matching the workspace switcher.
class SoftSearchField extends StatelessWidget {
  const SoftSearchField({
    super.key,
    this.controller,
    this.focusNode,
    this.textInputAction,
    this.hintText = 'Search…',
    this.onChanged,
    this.onSubmitted,
    this.autofocus = false,
    this.dense = false,
    this.trailing,
    this.enabled = true,
    this.readOnly = false,
    this.onTap,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final TextInputAction? textInputAction;
  final String hintText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final bool autofocus;
  final bool dense;
  final Widget? trailing;
  final bool enabled;
  final bool readOnly;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return ThemeChrome.searchFrame(
      context,
      TextField(
        controller: controller,
        focusNode: focusNode,
        textInputAction: textInputAction,
        autofocus: autofocus,
        enabled: enabled,
        readOnly: readOnly,
        onTap: onTap,
        onChanged: onChanged,
        onSubmitted: onSubmitted,
        style: TextStyle(
          fontSize: dense ? AppText.label : AppText.body,
          height: 1.4,
          color: p.ink,
        ),
        textAlignVertical: TextAlignVertical.center,
        decoration: ThemeChrome.searchDecoration(
          context,
          hintText: context.l10n.data(hintText),
          dense: dense,
          prefixIcon: Padding(
            padding: const EdgeInsetsDirectional.only(start: 14, end: 10),
            child: Icon(AppIcons.search, size: 20, color: p.muted),
          ),
          suffixIcon: trailing,
        ),
      ),
    );
  }
}
