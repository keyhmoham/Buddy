import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../theme/style_context.dart';
import 'app_menu.dart';
import 'page_parts.dart';
import 'quiet_list.dart';

/// One thing to do with what was pressed, for [showActions].
typedef AppAction<T> = ({T value, IconData icon, String label, bool danger});

/// Lists what can be done with something and resolves to the choice, or null:
/// a bottom sheet on phones, a small panel beside [anchor] or [at] elsewhere.
Future<T?> showActions<T>(
  BuildContext context,
  List<AppAction<T>> actions, {
  String title = '',
  BuildContext? anchor,
  Offset? at,
}) => showAppPicker<T>(
  context: context,
  anchor: anchor,
  anchorPoint: at,
  maxWidth: 320,
  builder: (context) => SingleChildScrollView(
    padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 16)),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (title.isNotEmpty) SheetTitle(title),
        QuietList(
          children: [
            for (final a in actions)
              QuietTile(
                icon: a.icon,
                label: context.l10n.dataLoose(a.label),
                danger: a.danger,
                trailing: const SizedBox.shrink(),
                onTap: () => Navigator.pop(context, a.value),
              ),
          ],
        ),
      ],
    ),
  ),
);
