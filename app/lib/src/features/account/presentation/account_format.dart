import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';





String credits(dynamic v) =>
    v == null ? '—' : formatLedgerCredits(asJsonNum(v), exact: true);

String signedCredits(dynamic v) =>
    '${asJsonNum(v) >= 0 ? '+' : ''}${formatLedgerCredits(asJsonNum(v), exact: true)}';

String usd(dynamic v) => formatLedgerUsd(asJsonNum(v));

String accountDate(dynamic v) =>
    appDigits(_dateText(v));

String _dateText(dynamic v) {
  if (v == null || '$v'.isEmpty) return '—';
  final d = DateTime.tryParse('$v');
  if (d == null) return '$v';
  final x = d.toLocal();
  return '${x.year}-${x.month.toString().padLeft(2, '0')}-${x.day.toString().padLeft(2, '0')} ${x.hour.toString().padLeft(2, '0')}:${x.minute.toString().padLeft(2, '0')}';
}

Widget primary(String a, String b) => Column(
  crossAxisAlignment: CrossAxisAlignment.start,
  children: [
    Builder(
      builder: (context) =>
          Text(a, style: TextStyle(fontWeight: context.weight(700))),
    ),
    if (b.isNotEmpty)
      Builder(
        builder: (context) => Text(
          b,
          style: TextStyle(
            fontSize: context.text.small,
            color: Theme.of(context).colorScheme.onSurfaceVariant,
          ),
        ),
      ),
  ],
);
