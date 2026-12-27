import 'dart:math' as math;

import 'package:buddy/src/elpian/core/lenient.dart';
import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import 'data_widgets.dart';
import 'palette.dart';
import 'values.dart';

/// Label → value pairs (a description list), in one or more columns.
class KeyValueList extends StatelessWidget {
  const KeyValueList({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final items = <(String, Widget)>[];
    final style = TextStyle(
        fontSize: context.text.label,
        color: p.textPrimary,
        fontWeight: context.weight(500),
        fontFeatures: const [FontFeature.tabularFigures()]);
    Widget valueOf(Object? v, String? format, String? type) {
      if (type == 'trend') {
        return TrendText(value: asNum(v), format: format, style: style);
      }
      if (type == 'badge') {
        return Pill(
            text: formatValue(v, format),
            color: p.parse(asText(v).toLowerCase()) ?? p.accent);
      }
      if (v is List) {
        return Text(v.map((x) => formatValue(x, format)).join(', '),
            style: style);
      }
      return Text(formatValue(v, format), style: style);
    }

    // A facts card is one KeyValue per row: {label, value} on the node
    // itself, not a list under items.
    var raw = props['items'] ??
        props['fields'] ??
        props['pairs'] ??
        props['entries'] ??
        props['facts'] ??
        props['metrics'] ??
        props['rows'] ??
        props['data'];
    if (raw == null) {
      final label = props['label'] ?? props['title'] ?? props['name'];
      final value = props['value'] ??
          props['text'] ??
          props['content'] ??
          props['subtitle'] ??
          props['amount'];
      if (label != null || value != null) {
        raw = [
          {'label': label ?? '', 'value': value ?? ''}
        ];
      }
    }
    for (final pair in recordPairs(
      raw,
      labels: props['labels'] is Map ? asMap(props['labels']) : null,
      formats: props['formats'] is Map ? asMap(props['formats']) : null,
    )) {
      items.add((pair.label, valueOf(pair.value, pair.format, pair.type)));
    }
    if (items.isEmpty) return const SizedBox.shrink();
    final columns = asInt(props['columns'], 1).clamp(1, 4);
    final vertical = props['layout'] == 'vertical' || columns > 1;
    Widget entry((String, Widget) e) => vertical
        ? Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 6)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(e.$1,
                    style: TextStyle(fontSize: context.text.small, color: p.textSecondary)),
                SizedBox(height: context.space(2)),
                e.$2,
              ],
            ),
          )
        : Container(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: p.grid))),
            child: Row(children: [
              Expanded(
                  child: Text(e.$1,
                      style: TextStyle(fontSize: context.text.label, color: p.textSecondary))),
              SizedBox(width: context.space(12)),
              Flexible(
                  child: Align(alignment: AlignmentDirectional.centerEnd, child: e.$2)),
            ]),
          );
    if (columns == 1) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [for (final e in items) entry(e)],
      );
    }
    return LayoutBuilder(builder: (context, box) {
      final cols = math.max(1, math.min(columns, (box.maxWidth / 140).floor()));
      final w = (box.maxWidth - (cols - 1) * 16) / cols;
      return Wrap(
        spacing: context.space(16),
        children: [for (final e in items) SizedBox(width: w, child: entry(e))],
      );
    });
  }
}

/// A vertical timeline of events: a dot per event (its status color and
/// icon), title, time and description.
class TimelineView extends StatelessWidget {
  const TimelineView({super.key, required this.props, this.onSelect});
  final Map<String, dynamic> props;
  final void Function(Map<String, dynamic> detail)? onSelect;

  @override
  Widget build(BuildContext context) {
    final p = VizPalette.of(context);
    final rows = asRows(props['data'] ?? props['items']);
    final tf = '${props['titleField'] ?? 'title'}';
    final sf = '${props['descriptionField'] ?? 'description'}';
    final timeField = '${props['timeField'] ?? 'time'}';
    final timeFormat = looseStr(props['timeFormat']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i++)
          InkWell(
            onTap: onSelect == null
                ? null
                : () => onSelect!({'index': i, 'row': rows[i]}),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    width: 24,
                    child: Column(children: [
                      Container(
                        width: 2,
                        height: 6,
                        color: i == 0 ? Colors.transparent : p.grid,
                      ),
                      _dot(rows[i], p),
                      Expanded(
                        child: Container(
                          width: 2,
                          color: i == rows.length - 1
                              ? Colors.transparent
                              : p.grid,
                        ),
                      ),
                    ]),
                  ),
                  SizedBox(width: context.space(10)),
                  Expanded(
                    child: Padding(
                      padding: context.insets(const EdgeInsets.only(bottom: 14, top: 2)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Row(children: [
                            Expanded(
                              child: Text(
                                  asText(field(rows[i], tf) ??
                                      field(rows[i], 'label')),
                                  style: TextStyle(
                                      fontSize: context.text.body,
                                      fontWeight: context.weight(600),
                                      color: p.textPrimary)),
                            ),
                            if (field(rows[i], timeField) != null)
                              Text(
                                  formatValue(
                                      field(rows[i], timeField), timeFormat),
                                  style:
                                      VizText.label(p).copyWith(fontSize: context.text.small)),
                          ]),
                          if (field(rows[i], sf) != null ||
                              field(rows[i], 'subtitle') != null)
                            Padding(
                              padding: context.insets(const EdgeInsets.only(top: 2)),
                              child: Text(
                                  asText(field(rows[i], sf) ??
                                      field(rows[i], 'subtitle')),
                                  style: TextStyle(
                                      fontSize: context.text.label, color: p.textSecondary)),
                            ),
                          if (field(rows[i], 'status') != null)
                            Padding(
                              padding: context.insets(const EdgeInsets.only(top: 6)),
                              child: Pill(
                                  text: asText(field(rows[i], 'status')),
                                  color: p.status(
                                      asText(field(rows[i], 'status')))),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _dot(Map<String, dynamic> row, VizPalette p) {
    final status = looseStr(row['status']);
    final color =
        p.parse(row['color']) ?? (status != null ? p.status(status) : p.accent);
    final icon = iconFor(row['icon']);
    if (icon != null) {
      return Container(
        width: 24,
        height: 24,
        decoration: BoxDecoration(
          color: p.tonal(color, 1.8),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, size: 14, color: p.onTonal(color)),
      );
    }
    return Container(
      width: 12,
      height: 12,
      margin: const EdgeInsets.symmetric(vertical: 5),
      decoration: BoxDecoration(
        color: color,
        shape: BoxShape.circle,
        border: Border.all(color: p.surface, width: 2),
      ),
    );
  }
}
