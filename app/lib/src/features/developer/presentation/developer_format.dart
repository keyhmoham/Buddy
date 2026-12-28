import 'package:flutter/services.dart';

import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../shared/console/console_rows.dart';

/// Where the developer API answers, set at build time
/// (`--dart-define=DEVELOPER_API_BASE=https://api.example.com/v1`). Empty
/// when the node's admin has not given it its own host.
const String kDeveloperApiBase = String.fromEnvironment('DEVELOPER_API_BASE');

String usd(dynamic units) => formatLedgerUsd(asJsonNum(units));

String count(dynamic v) {
  final n = asJsonNum(v);
  if (n >= 1e6) return '${(n / 1e6).toStringAsFixed(1)}M';
  if (n >= 1e3) return '${(n / 1e3).toStringAsFixed(1)}K';
  return n.round().toString();
}

String developerDate(dynamic v) {
  final t = DateTime.tryParse('${v ?? ''}')?.toLocal();
  if (t == null || t.year < 2000) return '—';
  String two(int n) => n.toString().padLeft(2, '0');
  return '${t.year}-${two(t.month)}-${two(t.day)} ${two(t.hour)}:${two(t.minute)}';
}

/// Puts [text] on the clipboard, from a row.
RowAction copyAction(String label, String text, {bool first = false}) =>
    RowAction(label, AppIcons.copy, () => Clipboard.setData(ClipboardData(text: text)), first: first);
