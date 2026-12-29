import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/action_list.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import 'console_cards.dart';
import 'console_text.dart';

/// One thing that can be done with a row.
class RowAction {
  const RowAction(this.label, this.icon, this.onTap, {this.danger = false, this.first = false});
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool danger;

  /// What the row waits for: it keeps its own button on a phone.
  final bool first;
}

/// What can be done with a row: the first two as buttons where there is room for
/// them, the rest in a menu, and all of it there on a phone. What cannot be
/// undone is always in the menu.
class RowActions extends StatelessWidget {
  const RowActions(this.actions, {super.key});
  final List<RowAction> actions;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final alone = actions.length == 1;
    var inline = 2;
    final shown = [
      for (final a in actions)
        if (alone || a.first || (!phone && !a.danger && inline-- > 0)) a,
    ];
    final rest = [
      for (final a in actions)
        if (!shown.contains(a)) a,
    ];
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (final a in shown)
          IconButton(
            tooltip: a.label,
            onPressed: a.onTap,
            icon: Icon(
              a.icon,
              size: context.iconSize(20),
              color: a.danger
                  ? Theme.of(context).colorScheme.error
                  : a.first
                  ? context.palette.accentText
                  : context.palette.secondary,
            ),
          ),
        if (rest.isNotEmpty)
          Builder(
            builder: (context) => IconButton(
              tooltip: context.l10n.moreActions,
              onPressed: () async {
                final picked = await showActions<RowAction>(context, [
                  for (final a in rest) (value: a, icon: a.icon, label: a.label, danger: a.danger),
                ], anchor: context);
                picked?.onTap();
              },
              icon: Icon(AppIcons.more, size: context.iconSize(20), color: context.palette.secondary),
            ),
          ),
      ],
    );
  }
}

/// Something that can be done with the whole of a list or a page.
class PageAction {
  const PageAction(this.label, this.icon, this.onTap, {this.main = false});
  final String label;
  final IconData icon;
  final VoidCallback? onTap;
  final bool main;
}

/// [PageAction]s beside a search or a title: buttons with their names, round
/// ones on a phone.
class PageActions extends StatelessWidget {
  const PageActions(this.actions, {super.key});
  final List<PageAction> actions;

  @override
  Widget build(BuildContext context) {
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    // As tall as what stands beside them, once that is known.
    return LayoutBuilder(
      builder: (context, constraints) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: !phone && constraints.hasBoundedHeight
            ? CrossAxisAlignment.stretch
            : CrossAxisAlignment.center,
        spacing: context.space(8),
        children: [
          for (final a in actions)
            if (phone)
              RoundAction(icon: a.icon, tooltip: context.l10n.dataLoose(a.label), onPressed: a.onTap, primary: a.main)
            else if (a.main)
              FilledButton.icon(
                onPressed: a.onTap,
                icon: Icon(a.icon, size: context.iconSize(18)),
                label: ConsoleText(a.label),
              )
            else
              OutlinedButton.icon(
                onPressed: a.onTap,
                icon: Icon(a.icon, size: context.iconSize(18)),
                label: ConsoleText(a.label),
              ),
        ],
      ),
    );
  }
}

/// One thing of the node in a list: its picture, its name, how it is doing,
/// what is known of it and what can be done with it.
class ConsoleRow extends StatelessWidget {
  const ConsoleRow({
    super.key,
    this.leading,
    required this.title,
    this.titleLines = 1,
    this.subtitle = '',
    this.copyable = false,
    this.status = '',
    this.actions = const [],
    this.end,
    this.onTap,
  });
  final Widget? leading;
  final String title;
  final int titleLines;
  final String subtitle;

  /// The second line is an address or an id, which people copy.
  final bool copyable;
  final String status;
  final List<RowAction> actions;

  /// A switch or a button, before the actions.
  final Widget? end;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final style = AppRow.subtitleStyle(context);
    final phone = MediaQuery.sizeOf(context).width < Breakpoints.compact;
    final says = context.l10n.dataLoose(subtitle);
    final lines = [
      // On a phone the name needs the width, so how it is doing goes under it.
      if (phone && status.isNotEmpty) ConsoleStatusText(status),
      if (says.isNotEmpty)
        copyable
            ? SelectableText(says, style: style)
            : Text(says, maxLines: 2, overflow: TextOverflow.ellipsis, style: style),
    ];
    final ends = [
      if (!phone && status.isNotEmpty) ConsoleStatus(status),
      ?end,
      if (actions.isNotEmpty) RowActions(actions),
    ];
    return AppRow(
      leading: leading,
      title: context.l10n.dataLoose(title),
      titleLines: titleLines,
      subtitle: lines.isEmpty
          ? null
          : Column(crossAxisAlignment: CrossAxisAlignment.start, children: [for (final line in lines) line]),
      onTap: onTap,
      end: ends.isEmpty
          ? null
          : Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                for (final (i, e) in ends.indexed) ...[if (i > 0) SizedBox(width: context.space(6)), e],
              ],
            ),
    );
  }
}

/// A row that opens to show the rest of what is known, in place.
class ConsoleFold extends StatefulWidget {
  const ConsoleFold({
    super.key,
    this.leading,
    required this.title,
    this.subtitle = '',
    this.status = '',
    this.open = false,
    required this.children,
  });
  final Widget? leading;
  final String title;
  final String subtitle;
  final String status;

  /// Whether it starts open.
  final bool open;
  final List<Widget> children;

  @override
  State<ConsoleFold> createState() => _ConsoleFoldState();
}

class _ConsoleFoldState extends State<ConsoleFold> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        expanded: _open,
        child: ConsoleRow(
          leading: widget.leading,
          title: widget.title,
          titleLines: 2,
          subtitle: widget.subtitle,
          status: widget.status,
          onTap: () => setState(() => _open = !_open),
          end: AnimatedRotation(
            turns: _open ? .5 : 0,
            duration: context.motion(180),
            child: Icon(AppIcons.chevronDown, size: context.iconSize(20), color: context.palette.muted),
          ),
        ),
      ),
      AnimatedSize(
        duration: context.motion(180),
        curve: context.motionCurve,
        alignment: Alignment.topCenter,
        child: !_open
            ? const SizedBox(width: double.infinity)
            : Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 16)),
                child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
              ),
      ),
    ],
  );
}

/// What can be decided about something that is open: full width on a phone, the
/// main one first; beside each other at the end elsewhere, the main one last.
class ConsoleChoices extends StatelessWidget {
  const ConsoleChoices(this.buttons, {super.key});
  final List<Widget> buttons;

  @override
  Widget build(BuildContext context) => MediaQuery.sizeOf(context).width < Breakpoints.compact
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: context.space(8),
          children: buttons.reversed.toList(),
        )
      : Wrap(alignment: WrapAlignment.end, spacing: context.space(8), runSpacing: context.space(8), children: buttons);
}

/// Rows of the node under their name, or what to say when there are none.
class ConsoleList extends StatelessWidget {
  const ConsoleList({
    super.key,
    required this.title,
    this.subtitle,
    this.trailing,
    required this.rows,
    required this.empty,
    this.emptyText = '',
    this.emptyIcon,
  });
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final List<Widget> rows;
  final String empty;
  final String emptyText;
  final IconData? emptyIcon;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ConsoleTitle(title, subtitle: subtitle, trailing: trailing),
      ListCard(
        // Without pictures the lines start where the names do.
        inset: rows.every((r) => r is ConsoleRow && r.leading == null) ? 12 : null,
        children: rows.isEmpty ? [ConsoleEmpty(empty, emptyText, icon: emptyIcon)] : rows,
      ),
    ],
  );
}
