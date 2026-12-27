import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../theme/pack_switch.dart';
import '../theme/style_context.dart';
import 'page_metrics.dart';
import 'page_parts.dart';
import 'page_tiles.dart';
import 'row_parts.dart';

/// A row that may carry a second line under its name.
abstract interface class SubtitledRow {
  String? get subtitle;
}

/// One card of [QuietTile] rows.
class QuietList extends StatelessWidget {
  const QuietList({super.key, required this.children, this.inset});

  final List<Widget> children;

  /// How far past a row's start the line between two rows begins; by default
  /// at the rows' text.
  final double? inset;

  @override
  Widget build(BuildContext context) {
    // Rows with one line have a smaller icon. In a card that mixes both kinds
    // it stands in the room of the larger one, so all the names line up.
    final wide = children.any(
      (c) => c is SubtitledRow && ((c as SubtitledRow).subtitle ?? '').isNotEmpty,
    );
    return _WideIcons(
      wide: wide,
      child: ListCard(
        inset: inset ?? (wide ? context.metrics.avatar : 36) + context.metrics.rowGap,
        children: children,
      ),
    );
  }
}

class _WideIcons extends InheritedWidget {
  const _WideIcons({required this.wide, required super.child});
  final bool wide;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_WideIcons>()?.wide ?? false;

  @override
  bool updateShouldNotify(_WideIcons old) => old.wide != wide;
}

/// A row of a [QuietList]: an icon, a name, a line under it, and an arrow, a
/// value or a switch at its end.
class QuietTile extends StatelessWidget implements SubtitledRow {
  const QuietTile({
    super.key,
    this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.danger = false,
    this.warning = false,
    this.selected = false,
  });

  final IconData? icon;
  final String label;
  @override
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;

  /// Its page is the one open beside the list.
  final bool selected;

  /// Takes something away: red, with no square behind the icon.
  final bool danger;

  /// Needs the person: an amber icon.
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final line = subtitle ?? '';
    final wide = line.isNotEmpty || _WideIcons.of(context);
    final icon = this.icon;
    Widget? lead = icon == null
        ? null
        : danger
        ? Icon(icon, size: context.iconSize(20), color: p.danger)
        : IconTile(icon, size: line.isEmpty ? 36 : null, warning: warning);
    if (wide && lead != null) lead = SizedBox(width: 44, child: Center(child: lead));
    final row = AppRow(
      title: label,
      titleColor: danger ? p.danger : null,
      minHeight: line.isEmpty ? 56 : context.metrics.row,
      leading: lead,
      subtitle: line.isEmpty
          ? null
          : Text(
              line,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context),
            ),
      end: trailing ?? (onTap == null || danger ? null : const RowArrow()),
      onTap: onTap,
    );
    if (!selected) return row;
    return Semantics(
      selected: true,
      child: Ink(color: p.soft, child: row),
    );
  }
}

/// A [QuietTile] that turns something on and off.
class QuietSwitchTile extends StatelessWidget implements SubtitledRow {
  const QuietSwitchTile({
    super.key,
    this.icon,
    required this.label,
    required this.value,
    required this.onChanged,
    this.subtitle,
  });

  final IconData? icon;
  final String label;
  @override
  final String? subtitle;
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: QuietTile(
      icon: icon,
      label: label,
      subtitle: subtitle,
      onTap: onChanged == null ? null : () => onChanged!(!value),
      trailing: PackSwitch(value: value, onChanged: onChanged),
    ),
  );
}
