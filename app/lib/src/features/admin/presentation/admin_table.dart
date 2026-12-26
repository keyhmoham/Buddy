import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';

class AdminSearchField extends StatelessWidget {
  const AdminSearchField({
    super.key,
    required this.controller,
    required this.hint,
    this.onChanged,
    this.trailing,
  });
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Row(children: [
      Expanded(
        child: TextField(
          controller: controller,
          onChanged: onChanged,
          decoration: InputDecoration(
            isDense: true,
            hintText: hint,
            filled: true,
            fillColor: context.surfaceColor(SurfaceRole.inset),
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 20, vertical: 15),
            prefixIcon: const Padding(
              padding: EdgeInsetsDirectional.only(start: 6),
              child: Icon(AppIcons.search, size: 21),
            ),
            suffixIcon: controller.text.isEmpty
                ? null
                : IconButton(
                    tooltip: context.l10n.clear,
                    onPressed: () {
                      controller.clear();
                      onChanged?.call('');
                    },
                    icon: const Icon(AppIcons.close, size: 18)),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide.none),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide.none),
            focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(999),
                borderSide: BorderSide(color: scheme.primary, width: 2)),
          ),
        ),
      ),
      if (trailing != null) ...[const SizedBox(width: 10), trailing!],
    ]);
  }
}

/// One option of an [AdminFilterChips] row.
class AdminFilterOption<T> {
  const AdminFilterOption(this.value, this.label, {this.count, this.icon});
  final T value;
  final String label;
  final int? count;
  final IconData? icon;
}

/// A single-choice set of filter chips with optional counts. Wraps onto
/// more rows when the chips do not fit on one line.
class AdminFilterChips<T> extends StatelessWidget {
  const AdminFilterChips({
    super.key,
    required this.options,
    required this.selected,
    required this.onSelected,
  });
  final List<AdminFilterOption<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final option in options)
          ChoiceChip(
            selected: option.value == selected,
            showCheckmark: false,
            avatar: option.icon == null
                ? null
                : Icon(option.icon,
                    size: 17,
                    color: option.value == selected
                        ? scheme.onSecondaryContainer
                        : scheme.onSurfaceVariant),
            // A long label shortens instead of overflowing a narrow screen.
            label: Row(mainAxisSize: MainAxisSize.min, children: [
              Flexible(
                  child: Text(context.l10n.dataLoose(option.label),
                      maxLines: 1, overflow: TextOverflow.ellipsis)),
              if (option.count != null) ...[
                const SizedBox(width: 6),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                  decoration: BoxDecoration(
                      color: option.value == selected
                          ? scheme.onSecondaryContainer.withValues(alpha: .14)
                          : context.surfaceColor(SurfaceRole.inset),
                      borderRadius: BorderRadius.circular(999)),
                  child: Text('${option.count}',
                      style: const TextStyle(
                          fontSize: AppText.small, fontWeight: FontWeight.w700)),
                ),
              ],
            ]),
            onSelected: (_) => onSelected(option.value),
          ),
      ],
    );
  }
}

class AdminTableColumn {
  const AdminTableColumn(this.label,
      {this.width = 150, this.align = TextAlign.start});
  final String label;
  final double width;
  final TextAlign align;
}

class AdminDataTable extends StatelessWidget {
  const AdminDataTable({
    super.key,
    required this.columns,
    required this.rows,
    this.empty = 'Nothing to show.',
    this.onRowTap,
    this.selected,
  });

  final List<AdminTableColumn> columns;
  final List<List<Widget>> rows;
  final String empty;
  final ValueChanged<int>? onRowTap;
  final bool Function(int index)? selected;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    // Rows have 16 px horizontal padding on both sides. Include it in the
    // scroll extent so fixed-width cells never overflow the row itself.
    final natural = columns.fold<double>(0, (sum, col) => sum + col.width) + 32;
    // Column widths are minimums: on wide screens they grow proportionally so
    // the table fills the page; on narrow ones the table scrolls sideways.
    return LayoutBuilder(builder: (context, constraints) {
      final available =
          constraints.hasBoundedWidth ? constraints.maxWidth : natural;
      final scale =
          available > natural ? (available - 33) / (natural - 32) : 1.0;
      final width = available > natural ? available : natural;
      return _table(context, scheme, width, scale);
    });
  }

  Widget _table(
      BuildContext context, ColorScheme scheme, double width, double scale) {
    Widget cell(Widget child, AdminTableColumn col, {bool header = false}) =>
        SizedBox(
          width: col.width * scale,
          child: DefaultTextStyle.merge(
            style: TextStyle(
                color: header ? scheme.onSurfaceVariant : scheme.onSurface,
                fontSize: header ? 12 : 13,
                fontWeight: header ? FontWeight.w700 : FontWeight.w500),
            textAlign: col.align,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Align(
                alignment: col.align == TextAlign.end
                    ? AlignmentDirectional.centerEnd
                    : AlignmentDirectional.centerStart,
                child: child,
              ),
            ),
          ),
        );

    return Material(
      color: context.surfaceColor(SurfaceRole.card),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.innerOf(context)- 4)),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width,
          child: Column(children: [
            Container(
              color: context.surfaceColor(SurfaceRole.inset),
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 13),
              child: Row(children: [
                for (final col in columns)
                  cell(Text(context.l10n.dataLoose(col.label)), col, header: true),
              ]),
            ),
            if (rows.isEmpty)
              SizedBox(
                height: 120,
                child: Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Icon(AppIcons.inbox,
                        size: 26, color: scheme.onSurfaceVariant),
                    const SizedBox(height: 8),
                    Text(context.l10n.dataLoose(empty),
                        style: TextStyle(color: scheme.onSurfaceVariant)),
                  ]),
                ),
              ),
            for (var rowIndex = 0; rowIndex < rows.length; rowIndex++)
              Material(
                color: selected?.call(rowIndex) == true
                    ? ThemeRoles.selectedFill(context)
                    : Colors.transparent,
                child: InkWell(
                  onTap: onRowTap == null ? null : () => onRowTap!(rowIndex),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 60),
                    padding: const EdgeInsets.symmetric(
                        horizontal: 16, vertical: 10),
                    decoration: BoxDecoration(
                      border: rowIndex == 0
                          ? null
                          : Border(
                              top: BorderSide(
                                  color: scheme.outlineVariant
                                      .withValues(alpha: .35)),
                            ),
                    ),
                    child: Row(children: [
                      for (var i = 0; i < columns.length; i++)
                        cell(
                            i < rows[rowIndex].length
                                ? rows[rowIndex][i]
                                : const SizedBox.shrink(),
                            columns[i]),
                    ]),
                  ),
                ),
              ),
          ]),
        ),
      ),
    );
  }
}
