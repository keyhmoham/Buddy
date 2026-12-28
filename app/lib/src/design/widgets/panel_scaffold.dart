import 'package:flutter/material.dart';

import '../layout/breakpoints.dart';
import '../theme/style_context.dart';
import '../tokens/app_spacing.dart';
import 'page_parts.dart';
import 'sheet_body.dart';

/// Shared body chrome for modal panels (My bots, Market, Requests, …).
///
/// Composes a [header], an optional [toolbar] (search / tabs / filters), both of
/// which scroll away in a bottom sheet, and an expanded [body] with consistent outer padding and section gaps.
class PanelScaffold extends StatelessWidget {
  const PanelScaffold({super.key, required this.header, required this.body, this.toolbar, this.compact});

  final Widget header;

  /// Content between the header and the scrollable body (tabs, search, …).
  final Widget? toolbar;
  final Widget body;

  /// When null, compact mode is inferred from width &lt; 560.
  final bool? compact;

  @override
  Widget build(BuildContext context) {
    final isCompact = compact ?? MediaQuery.sizeOf(context).width < Breakpoints.compact;
    return Padding(
      padding: AppSpacing.panelPadding(isCompact),
      child: SheetBody(
        top: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // In line with the names of the sections.
            Padding(padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 4)), child: header),
            if (toolbar != null) ...[const SizedBox(height: AppSpacing.sm + 2), toolbar!],
            SizedBox(height: context.space(AppSpacing.sm)),
          ],
        ),
        body: body,
      ),
    );
  }
}

/// Quiet section caption used above grids and lists.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: SectionTitle.styleOf(context));
  }
}
