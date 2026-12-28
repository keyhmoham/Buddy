import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/customization/props/shape_props.dart';
import '../../design/theme/shapes.dart';
import '../../design/theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/theme_surface.dart';
import 'app_text_field.dart';
import 'glass_surface.dart';
import 'page_parts.dart';

/// Something to copy or to read as it is: a key, an address, what a program
/// answered. Its button copies all of it.
class CopyBox extends StatefulWidget {
  const CopyBox(this.text, {super.key, this.label = '', this.code = true});
  final String text;

  /// What it is, above it.
  final String label;

  /// Letters of one width, left to right in every language.
  final bool code;

  @override
  State<CopyBox> createState() => _CopyBoxState();
}

class _CopyBoxState extends State<CopyBox> {
  bool _copied = false;

  Future<void> _copy() async {
    await Clipboard.setData(ClipboardData(text: widget.text));
    if (mounted) setState(() => _copied = true);
  }

  @override
  void didUpdateWidget(CopyBox old) {
    super.didUpdateWidget(old);
    if (old.text != widget.text) _copied = false;
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette, code = widget.code;
    final box = DecoratedBox(
      decoration: ShapeDecoration(
        color: OnCard.of(context) ? context.surfaceColor(SurfaceRole.inset) : p.field,
        shape: context.style.shape(context.style(ShapeProps.field)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 12, 4, 12)),
              child: SelectableText(
                widget.text,
                textDirection: code ? TextDirection.ltr : null,
                style: TextStyle(
                  fontFamily: code ? 'monospace' : null,
                  fontSize: context.text.label,
                  height: 1.45,
                  color: p.ink,
                ),
              ),
            ),
          ),
          if (widget.text.trim().isNotEmpty)
            RoundAction(
              icon: _copied ? AppIcons.check : AppIcons.copy,
              tooltip: _copied ? context.l10n.copied : context.l10n.copy,
              iconSize: 20,
              onPressed: _copy,
            ),
        ],
      ),
    );
    if (widget.label.isEmpty) return box;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [AppFieldLabel(widget.label), box],
    );
  }
}
