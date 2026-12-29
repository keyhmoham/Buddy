import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/layout/breakpoints.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/widgets/app_tag.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/soft_search_field.dart';
import 'console_cards.dart';
import 'console_rows.dart';
import 'console_text.dart';

/// The search of a page, with a button beside it when it has one.
class ConsoleSearchField extends StatelessWidget {
  const ConsoleSearchField({super.key, required this.controller, required this.hint, this.onChanged, this.trailing});
  final TextEditingController controller;
  final String hint;
  final ValueChanged<String>? onChanged;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final field = Expanded(
      child: SoftSearchField(controller: controller, hintText: hint, onChanged: onChanged),
    );
    if (trailing == null || MediaQuery.sizeOf(context).width < Breakpoints.compact) {
      return Row(
        children: [
          field,
          if (trailing != null) ...[SizedBox(width: context.space(8)), trailing!],
        ],
      );
    }
    // Beside the field, the buttons are as tall as it is.
    return FieldBeside(
      spacing: context.space(8),
      field: SoftSearchField(controller: controller, hintText: hint, onChanged: onChanged),
      beside: trailing!,
    );
  }
}

/// One option of an [ConsoleFilters] row.
class ConsoleFilter<T> {
  const ConsoleFilter(this.value, this.label, {this.count, this.icon});
  final T value;
  final String label;
  final int? count;
  final IconData? icon;
}

/// Which of the rows to show, with how many there are of each.
class ConsoleFilters<T> extends StatelessWidget {
  const ConsoleFilters({super.key, required this.options, required this.selected, required this.onSelected});
  final List<ConsoleFilter<T>> options;
  final T selected;
  final ValueChanged<T> onSelected;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: double.infinity,
    child: ChoiceChips(
      labels: [
        for (final o in options)
          o.count == null
              ? context.l10n.dataLoose(o.label)
              : '${context.l10n.dataLoose(o.label)}  ${localDigits(context, '${o.count}')}',
      ],
      selected: options.indexWhere((o) => o.value == selected),
      onSelected: (i) => onSelected(options[i].value),
    ),
  );
}

class ConsoleColumn {
  const ConsoleColumn(this.label, {this.width = 150, this.align = TextAlign.start});
  final String label;
  final double width;
  final TextAlign align;
}

/// Rows with several values each: a table where there is room for its columns,
/// a list on a phone, where nobody should have to scroll sideways to read a
/// row. [pageSize] rows are drawn at a time.
class ConsoleTable extends StatefulWidget {
  const ConsoleTable({
    super.key,
    required this.columns,
    required this.rows,
    this.empty = 'Nothing to show.',
    this.onRowTap,
    this.selected,
  });

  final List<ConsoleColumn> columns;
  final List<List<Widget>> rows;
  final String empty;
  final ValueChanged<int>? onRowTap;
  final bool Function(int index)? selected;

  static const pageSize = 50;

  @override
  State<ConsoleTable> createState() => _ConsoleTableState();
}

class _ConsoleTableState extends State<ConsoleTable> {
  int _pages = 1;

  @override
  Widget build(BuildContext context) {
    final rows = widget.rows.take(_pages * ConsoleTable.pageSize).toList();
    if (rows.isEmpty) return ListCard(children: [ConsoleEmpty(widget.empty, '')]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        LayoutBuilder(
          builder: (context, constraints) => constraints.maxWidth < Breakpoints.compact
              ? ListCard(
                  inset: 16,
                  children: [
                    for (final (i, cells) in rows.indexed)
                      _TableCard(
                        columns: widget.columns,
                        cells: cells,
                        selected: widget.selected?.call(i) == true,
                        onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(i),
                      ),
                  ],
                )
              : _table(context, rows, constraints.maxWidth),
        ),
        if (rows.length < widget.rows.length) ...[
          SizedBox(height: context.space(12)),
          WideButton(label: context.l10n.showMore, quiet: true, onPressed: () => setState(() => _pages++)),
        ],
      ],
    );
  }

  Widget _table(BuildContext context, List<List<Widget>> rows, double available) {
    final scheme = Theme.of(context).colorScheme;
    // Rows have a horizontal padding on both sides. Include it in the scroll
    // extent so fixed-width cells never overflow the row itself.
    final sides = context.space(16) * 2;
    double sum(Iterable<ConsoleColumn> columns) => columns.fold(0, (sum, col) => sum + col.width);
    // Buttons keep their size.
    final still = {
      for (final (i, col) in widget.columns.indexed)
        if (i < rows.first.length && _TableCard._act(rows.first[i])) col,
    };
    final natural = sides + sum(widget.columns);
    // The other columns share what there is: they grow to fill a wide page and
    // give a little on a narrower one. Only past that the table scrolls sideways.
    final share = (available - sides - sum(still) - 1) / (natural - sides - sum(still));
    final scale = share >= .8 ? share : 1.0;
    final width = scale == share ? available : natural;
    Widget cell(Widget child, ConsoleColumn col, {bool header = false}) => SizedBox(
      width: still.contains(col) ? col.width : col.width * scale,
      child: DefaultTextStyle.merge(
        style: TextStyle(
          color: header ? scheme.onSurfaceVariant : scheme.onSurface,
          fontSize: header ? context.text.small : context.text.label,
          fontWeight: header ? context.weight(600) : context.weight(500),
        ),
        textAlign: col.align,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        child: Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
          child: Align(
            alignment: col.align == TextAlign.end ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
            child: child,
          ),
        ),
      ),
    );

    return GlassSurface(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: SizedBox(
          width: width,
          child: Column(
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 8)),
                child: Row(
                  children: [
                    for (final col in widget.columns) cell(Text(context.l10n.dataLoose(col.label)), col, header: true),
                  ],
                ),
              ),
              for (final (index, cells) in rows.indexed) ...[
                const RowLine(inset: 16),
                Material(
                  color: widget.selected?.call(index) == true ? ThemeRoles.selectedFill(context) : Colors.transparent,
                  child: InkWell(
                    onTap: widget.onRowTap == null ? null : () => widget.onRowTap!(index),
                    child: Container(
                      constraints: const BoxConstraints(minHeight: 60),
                      padding: context.insets(const EdgeInsets.symmetric(horizontal: 16, vertical: 8)),
                      child: Row(
                        children: [
                          for (final (i, col) in widget.columns.indexed)
                            cell(i < cells.length ? cells[i] : const SizedBox.shrink(), col),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row of a table on a phone: what it is and what can be done with it on one
/// line; how it is doing and the other values, each with its name, below.
class _TableCard extends StatelessWidget {
  const _TableCard({required this.columns, required this.cells, required this.selected, this.onTap});
  final List<ConsoleColumn> columns;
  final List<Widget> cells;
  final bool selected;
  final VoidCallback? onTap;

  static bool _state(Widget cell) => cell is ConsoleStatus || cell is RoleBadge;
  static bool _act(Widget cell) => cell is RowActions || cell is RowButton;
  static bool _empty(Widget cell) => cell is ConsoleText && const {'', '—'}.contains(cell.data.trim());

  @override
  Widget build(BuildContext context) {
    final muted = context.palette.secondary;
    // A column without a name holds what comes before the row, such as a tick.
    final name = columns.indexWhere((c) => c.label.isNotEmpty);
    final values = [
      for (final (i, cell) in cells.indexed)
        if (i > name && !_state(cell) && !_act(cell) && !_empty(cell)) (columns[i].label, cell),
    ];
    return Material(
      color: selected ? ThemeRoles.selectedFill(context) : Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 10, 8, 10)),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: context.text.label, color: context.palette.ink),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ConstrainedBox(
                  constraints: const BoxConstraints(minHeight: 40),
                  child: Row(
                    children: [
                      for (final cell in cells.take(name)) cell,
                      Expanded(child: cells[name]),
                      SizedBox(width: context.space(8)),
                      for (final cell in cells)
                        if (_act(cell)) cell,
                    ],
                  ),
                ),
                if (values.isNotEmpty || cells.any(_state))
                  Padding(
                    padding: context.insetsDirectional(const EdgeInsetsDirectional.only(top: 6, end: 8)),
                    child: Wrap(
                      spacing: context.space(16),
                      runSpacing: context.space(4),
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        for (final cell in cells)
                          if (cell is ConsoleStatus)
                            ConsoleStatusText(cell.status)
                          else if (cell is RoleBadge && cell.admin)
                            cell,
                        for (final (label, value) in values)
                          Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                context.l10n.dataLoose(label),
                                style: TextStyle(fontSize: context.text.small, height: 1.5, color: muted),
                              ),
                              SizedBox(width: context.space(6)),
                              Flexible(
                                child: DefaultTextStyle.merge(
                                  style: TextStyle(fontSize: context.text.small, height: 1.5),
                                  child: value,
                                ),
                              ),
                            ],
                          ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class RoleBadge extends StatelessWidget {
  const RoleBadge({super.key, required this.admin});
  final bool admin;
  @override
  Widget build(BuildContext context) => admin
      ? AppTag(context.l10n.admin, color: Theme.of(context).colorScheme.primary, icon: AppIcons.shield)
      : const AppTag('Member');
}

Widget primaryCell(String primary, String secondary) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  mainAxisSize: MainAxisSize.min,
  children: [
    Builder(
      builder: (context) => ConsoleText(
        primary,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontWeight: context.weight(600)),
      ),
    ),
    if (secondary.isNotEmpty)
      Builder(
        builder: (context) => ConsoleText(
          secondary,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: context.text.small,
            fontWeight: context.weight(400),
            color: context.palette.secondary,
          ),
        ),
      ),
  ],
);

/// A field that takes the width left by [beside], and [beside] as tall as the
/// field (or taller, when it is, and the field then follows). No intrinsic
/// sizes are asked of either.
class FieldBeside extends RenderObjectWidget {
  const FieldBeside({super.key, required this.spacing, required this.field, required this.beside});
  final double spacing;
  final Widget field, beside;

  @override
  RenderObjectElement createElement() => _FieldBesideElement(this);

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderFieldBeside(spacing);

  @override
  void updateRenderObject(BuildContext context, _RenderFieldBeside renderObject) => renderObject.spacing = spacing;
}

class _FieldBesideElement extends RenderObjectElement {
  _FieldBesideElement(FieldBeside super.widget);

  Element? _field, _beside;

  @override
  _RenderFieldBeside get renderObject => super.renderObject as _RenderFieldBeside;

  @override
  void visitChildren(ElementVisitor visitor) {
    if (_field != null) visitor(_field!);
    if (_beside != null) visitor(_beside!);
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    final w = widget as FieldBeside;
    _field = inflateWidget(w.field, #field);
    _beside = inflateWidget(w.beside, #beside);
  }

  @override
  void update(FieldBeside newWidget) {
    super.update(newWidget);
    _field = updateChild(_field, newWidget.field, #field);
    _beside = updateChild(_beside, newWidget.beside, #beside);
  }

  @override
  void insertRenderObjectChild(RenderBox child, Symbol slot) =>
      slot == #field ? renderObject.field = child : renderObject.beside = child;

  @override
  void moveRenderObjectChild(RenderBox child, Object? oldSlot, Object? newSlot) {}

  @override
  void removeRenderObjectChild(RenderBox child, Symbol slot) =>
      slot == #field ? renderObject.field = null : renderObject.beside = null;
}

class _RenderFieldBeside extends RenderBox {
  _RenderFieldBeside(this._spacing);

  double _spacing;
  set spacing(double v) {
    if (v == _spacing) return;
    _spacing = v;
    markNeedsLayout();
  }

  RenderBox? _field, _beside;
  set field(RenderBox? v) {
    if (_field != null) dropChild(_field!);
    _field = v;
    if (v != null) adoptChild(v);
  }

  set beside(RenderBox? v) {
    if (_beside != null) dropChild(_beside!);
    _beside = v;
    if (v != null) adoptChild(v);
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _field?.attach(owner);
    _beside?.attach(owner);
  }

  @override
  void detach() {
    super.detach();
    _field?.detach();
    _beside?.detach();
  }

  @override
  void visitChildren(RenderObjectVisitor visitor) {
    if (_field != null) visitor(_field!);
    if (_beside != null) visitor(_beside!);
  }

  @override
  void redepthChildren() {
    if (_field != null) redepthChild(_field!);
    if (_beside != null) redepthChild(_beside!);
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! BoxParentData) child.parentData = BoxParentData();
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final b = _beside!.getDryLayout(BoxConstraints(maxWidth: constraints.maxWidth));
    final f = _field!.getDryLayout(BoxConstraints(maxWidth: constraints.maxWidth - b.width - _spacing));
    return constraints.constrain(Size(constraints.maxWidth, f.height > b.height ? f.height : b.height));
  }

  @override
  void performLayout() {
    final side = _beside!;
    final field = _field!;
    side.layout(BoxConstraints(maxWidth: constraints.maxWidth), parentUsesSize: true);
    final room = constraints.maxWidth - side.size.width - _spacing;
    field.layout(BoxConstraints(minWidth: room, maxWidth: room), parentUsesSize: true);
    final h = field.size.height > side.size.height ? field.size.height : side.size.height;
    side.layout(BoxConstraints.tightFor(width: side.size.width, height: h));
    field.layout(BoxConstraints.tightFor(width: room, height: h));
    (field.parentData! as BoxParentData).offset = Offset.zero;
    (side.parentData! as BoxParentData).offset = Offset(room + _spacing, 0);
    size = constraints.constrain(Size(constraints.maxWidth, h));
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final c in [_field, _beside]) {
      if (c != null) context.paintChild(c, offset + (c.parentData! as BoxParentData).offset);
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) {
    for (final c in [_beside, _field]) {
      if (c == null) continue;
      final hit = result.addWithPaintOffset(
        offset: (c.parentData! as BoxParentData).offset,
        position: position,
        hitTest: (result, transformed) => c.hitTest(result, position: transformed),
      );
      if (hit) return true;
    }
    return false;
  }
}
