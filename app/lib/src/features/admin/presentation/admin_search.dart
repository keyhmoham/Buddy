import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../shared/console/console_rows.dart';
import 'admin_sections.dart';

/// Finds a page of the console by its name.
class AdminSearch extends SearchDelegate<(int, int)?> {
  AdminSearch(this.entries);
  final List<(int, int, AdminPage)> entries;
  @override
  List<Widget> buildActions(BuildContext context) => [
    IconButton(onPressed: () => query = '', icon: const Icon(AppIcons.close)),
  ];
  @override
  Widget buildLeading(BuildContext context) =>
      IconButton(onPressed: () => close(context, null), icon: const Icon(AppIcons.chevronBack));
  @override
  Widget buildResults(BuildContext context) => buildSuggestions(context);
  @override
  Widget buildSuggestions(BuildContext context) {
    final q = query.toLowerCase().trim();
    final shown = entries.where(
      (e) =>
          q.isEmpty ||
          '${context.l10n.data(e.$3.label)} ${context.l10n.data(e.$3.hint)} ${e.$3.label}'.toLowerCase().contains(q),
    );
    return ListView(
      children: [
        for (final e in shown)
          ConsoleRow(
            leading: Icon(e.$3.icon),
            title: context.l10n.data(e.$3.label),
            subtitle: context.l10n.data(e.$3.hint),
            onTap: () => close(context, (e.$1, e.$2)),
          ),
      ],
    );
  }
}
