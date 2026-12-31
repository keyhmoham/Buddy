import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import '../tokens/theme_surface.dart';
import 'glass_surface.dart';
import 'page_metrics.dart';
import 'page_parts.dart';

/// The app's one field for free text: its name above it, where it stays while
/// something is typed, and a line under it. Use [SoftSearchField] to search.
///
/// It is read by a [Form] when there is one, and needs none.
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.initialValue,
    this.label = '',
    this.hint,
    this.help,
    this.error,
    this.icon,
    this.end,
    this.lines = 1,
    this.maxLines,
    this.maxLength,
    this.obscure = false,
    this.code = false,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.focusNode,
    this.keyboard,
    this.action,
    this.capitals = TextCapitalization.none,
    this.formatters,
    this.autofill,
    this.direction,
    this.align = TextAlign.start,
    this.onChanged,
    this.onSubmitted,
    this.validator,
  });

  final TextEditingController? controller;
  final String? initialValue;

  /// What the field is for, above it.
  final String label;

  /// An example in the empty field.
  final String? hint;

  /// What to know before typing, under it.
  final String? help;

  /// What is wrong with it, instead of [help].
  final String? error;

  /// At its start. A field of a kind everyone knows (an email, a password, a
  /// phone number, an address) has its sign by itself.
  final IconData? icon;

  /// At the end of the field: a unit, a button.
  final Widget? end;

  /// How many lines it shows; it grows to [maxLines] and scrolls from there.
  final int lines;
  final int? maxLines;
  final int? maxLength;

  /// Hidden as it is typed, with a button that shows it.
  final bool obscure;

  /// Letters of one width, for programs, keys and addresses.
  final bool code;
  final bool autofocus, enabled, readOnly;
  final FocusNode? focusNode;
  final TextInputType? keyboard;
  final TextInputAction? action;
  final TextCapitalization capitals;
  final List<TextInputFormatter>? formatters;
  final Iterable<String>? autofill;
  final TextDirection? direction;
  final TextAlign align;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FormFieldValidator<String>? validator;

  /// The fill of a field where it stands: on a white card it has to be the
  /// darker one, or nobody sees that there is a field.
  static Color? fillOf(BuildContext context) =>
      OnCard.of(context) && context.style(ControlProps.field) != FieldLook.outlined
      ? context.surfaceColor(SurfaceRole.inset)
      : null;

  IconData? get _sign =>
      icon ??
      (obscure
          ? AppIcons.lock
          : switch (keyboard) {
              TextInputType.emailAddress => AppIcons.mail,
              TextInputType.phone => AppIcons.phone,
              TextInputType.url => AppIcons.link,
              _ => null,
            });

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField> {
  bool _shown = false;

  Widget? _end(BuildContext context) =>
      widget.end ??
      (widget.obscure
          ? IconButton(
              tooltip: _shown ? context.l10n.hideLabel : context.l10n.showLabel,
              onPressed: () => setState(() => _shown = !_shown),
              icon: Icon(_shown ? AppIcons.eyeOff : AppIcons.eye, size: context.iconSize(20)),
            )
          : null);

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final lines = widget.lines, hidden = widget.obscure && !_shown, end = _end(context);
    final most = widget.obscure ? 1 : (widget.maxLines ?? (lines > 1 ? lines + 4 : 1));
    final field = TextFormField(
      controller: widget.controller,
      initialValue: widget.initialValue,
      focusNode: widget.focusNode,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      obscureText: hidden,
      autocorrect: !widget.obscure && !widget.code,
      enableSuggestions: !widget.obscure && !widget.code,
      minLines: widget.obscure ? 1 : lines,
      maxLines: most,
      maxLength: widget.maxLength,
      // The count is of use near the end of the room only.
      buildCounter: (context, {required currentLength, required isFocused, required maxLength}) =>
          maxLength == null || currentLength < maxLength * .8
          ? null
          : Text(localDigits(context, '$currentLength / $maxLength')),
      keyboardType: widget.keyboard ?? (most > 1 ? TextInputType.multiline : null),
      textInputAction: widget.action,
      textCapitalization: widget.capitals,
      inputFormatters: widget.formatters,
      autofillHints: widget.autofill,
      textDirection: widget.direction ?? (widget.code ? TextDirection.ltr : null),
      textAlign: widget.align,
      onChanged: widget.onChanged,
      onFieldSubmitted: widget.onSubmitted,
      validator: widget.validator,
      style: TextStyle(
        fontSize: widget.code ? context.text.label : context.text.body,
        height: 1.45,
        fontFamily: widget.code ? 'monospace' : null,
        color: widget.enabled ? p.ink : p.muted,
      ),
      decoration: InputDecoration(
        hintText: widget.hint,
        helperText: widget.help,
        helperMaxLines: 4,
        errorText: widget.error,
        errorMaxLines: 4,
        fillColor: AppTextField.fillOf(context),
        prefixIcon: widget._sign == null ? null : Icon(widget._sign, size: context.iconSize(20)),
        suffixIcon: end,
        suffixIconConstraints: end == null ? null : const BoxConstraints(minHeight: 44),
      ),
    );
    if (widget.label.isEmpty) return field;
    final named = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [AppFieldLabel(widget.label), field],
    );
    // A reader hears the name with the field; a button in it stays its own.
    return end == null ? MergeSemantics(child: named) : named;
  }
}

/// A small heading above a group of controls.
class AppFieldLabel extends StatelessWidget {
  const AppFieldLabel(this.label, {super.key, this.hint, this.trailing});
  final String label;
  final String? hint;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 6)),
      child: LayoutBuilder(
        builder: (context, constraints) => Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: SectionTitle.styleOf(context)),
                  if (hint != null) ...[
                    SizedBox(height: context.space(2)),
                    Text(
                      hint!,
                      style: TextStyle(fontSize: context.text.small, height: 1.3, color: scheme.onSurfaceVariant),
                    ),
                  ],
                ],
              ),
            ),
            if (trailing != null) ...[
              SizedBox(width: context.space(8)),
              // Never more than about half the row: long values shrink with
              // an ellipsis instead of overflowing or squeezing the label.
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: constraints.maxWidth * .55),
                child: trailing!,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
