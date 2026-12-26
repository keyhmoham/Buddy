import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/billing_units.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/page_metrics.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../design/widgets/row_parts.dart';

/// What the models of a space's rooms and agents used, from
/// `spaces.usage_summary`.
class SpaceUsage extends StatelessWidget {
  const SpaceUsage({super.key, required this.usage, this.onSetBudget});
  final Map<String, dynamic> usage;

  /// Null for someone who may not set how much the space can spend.
  final VoidCallback? onSetBudget;

  int _n(Map<dynamic, dynamic> of, String key) =>
      (of[key] as num?)?.toInt() ?? 0;

  List<Map<dynamic, dynamic>> _rows(String key) => [
    ...?(usage[key] as List?)?.whereType<Map<dynamic, dynamic>>(),
  ];

  String _total(BuildContext context) {
    final l10n = context.l10n;
    final read = _n(usage, 'total_in'), written = _n(usage, 'total_out');
    final cost = _n(usage, 'total_cost');
    if (read == 0 && written == 0) return l10n.noTokenUsageYet;
    return cost > 0
        ? l10n.tokensInOutCost(
            '$read',
            '$written',
            formatLedgerCredits(cost, exact: true),
          )
        : l10n.tokensInOut('$read', '$written');
  }

  @override
  Widget build(BuildContext context) => ProfileSection(
    title: context.l10n.llmUsage,
    children: [
      AppRow(
        leading: const IconTile(AppIcons.zap),
        title: localDigits(context, _total(context)),
        titleLines: 2,
        end: onSetBudget == null
            ? null
            : RowButton(label: context.l10n.setBudget, onPressed: onSetBudget),
      ),
      for (final (title, rows) in [
        (context.l10n.perRoomChat, _rows('rooms')),
        (context.l10n.perAgent, _rows('agents')),
      ])
        if (rows.isNotEmpty) _breakdown(context, title, rows),
    ],
  );

  Widget _breakdown(
    BuildContext context,
    String title,
    List<Map<dynamic, dynamic>> rows,
  ) => Padding(
    padding: context.insets(const EdgeInsets.all(12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(title, style: AppRow.titleStyle(context)),
        for (final row in rows)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 6)),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    _label(context, row),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(
                  localDigits(
                    context,
                    '${context.l10n.inOut2(_n(row, 'tokens_in'), _n(row, 'tokens_out'))}'
                    ' · ${_n(row, 'requests')}×',
                  ),
                  style: AppRow.subtitleStyle(context),
                ),
              ],
            ),
          ),
      ],
    ),
  );

  String _label(BuildContext context, Map<dynamic, dynamic> row) {
    final label = row['label'] as String? ?? '';
    if (label.isNotEmpty && label != '_') return label;
    return row['key'] == '_' ? context.l10n.workspace : context.l10n.room2;
  }
}
