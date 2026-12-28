import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/row_parts.dart';

/// An app on a list of apps to add.
class AppToAdd extends StatelessWidget {
  const AppToAdd({
    super.key,
    required this.name,
    required this.picture,
    required this.about,
    required this.onAdd,
    this.below,
    this.mark,
    this.problem = '',
    this.busy = false,
    this.added = false,
    this.onTap,
  });
  final String name, about, problem;
  final Widget picture;
  final Widget? below, mark;
  final bool busy, added;
  final VoidCallback? onAdd, onTap;

  @override
  Widget build(BuildContext context) => AppRow(
    title: name,
    leading: picture,
    mark: mark,
    onTap: onTap,
    subtitle: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(about, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
        ?below,
        if (problem.isNotEmpty)
          Text(problem, style: AppRow.subtitleStyle(context).copyWith(color: context.palette.danger)),
      ],
    ),
    end: added
        ? Semantics(
            label: context.l10n.added2,
            child: SizedBox.square(
              dimension: 44,
              child: Icon(AppIcons.check, size: context.iconSize(20), color: context.palette.accentText),
            ),
          )
        : RowButton(label: context.l10n.add2, busy: busy, onPressed: onAdd),
  );
}
