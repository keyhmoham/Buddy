import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../shared/brand/app_brand.dart';

/// The top of the chats: the title with its buttons, the search field, the
/// tabs, and the questions that wait for an answer.
class MessengerChrome extends StatelessWidget {
  const MessengerChrome({
    super.key,
    required this.title,
    required this.search,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.filterIndex,
    required this.onFilter,
    required this.onCompose,
    required this.filterNames,
    required this.filterCounts,
    this.bell,
    this.stories,
    this.onClose,
    this.requests = 0,
    this.onRequests,
    this.onConnect,
    this.bare = false,
  });

  /// Only the title: no search, filters or requests (the list below is not a list yet).
  final bool bare;

  /// Opens the messenger connection settings (a button by the compose one).
  final VoidCallback? onConnect;
  final Widget? bell;

  /// Whose stories there are, between the title and the search.
  final Widget? stories;

  /// Filter names, with the number each one shows (0: none).
  final List<String> filterNames;
  final List<int> filterCounts;

  final String title;
  final TextEditingController search;
  final VoidCallback onSearchChanged;
  final VoidCallback onClearSearch;
  final int filterIndex;
  final ValueChanged<int> onFilter;
  final Future<void> Function(BuildContext fabContext) onCompose;
  final VoidCallback? onClose;
  final int requests;
  final VoidCallback? onRequests;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        PageTop(
          title: title,
          leading: const TootiLogo(),
          actions: [
            if (onConnect != null)
              RoundAction(
                key: const ValueKey('connect-messengers'),
                icon: AppIcons.hub,
                tooltip: appL10n.data('Connect messengers'),
                onPressed: onConnect,
              ),
            ?bell,
            Builder(
              builder: (buttonContext) => RoundAction(
                icon: AppIcons.compose,
                tooltip: context.l10n.newLabel2,
                primary: true,
                onPressed: () => onCompose(buttonContext),
              ),
            ),
            if (onClose != null) RoundAction(icon: AppIcons.close, tooltip: context.l10n.close, onPressed: onClose),
          ],
        ),
        if (!bare) ...[
          ?stories,
          SoftSearchField(
            controller: search,
            hintText: context.l10n.searchChats,
            onChanged: (_) => onSearchChanged(),
            trailing: search.text.isEmpty
                ? null
                : RoundAction(
                    icon: AppIcons.close,
                    iconSize: 20,
                    tooltip: context.l10n.clear,
                    onPressed: onClearSearch,
                  ),
          ),
          // A bar of only All says nothing: it shows once a second kind of chat exists.
          if (filterNames.length > 1) ...[
            // The bar has 4 of its own above and below.
            SizedBox(height: context.space(4)),
            SegmentedTabBar(
              key: const ValueKey('chat-filters'),
              labels: filterNames,
              counts: filterCounts,
              selectedIndex: filterIndex,
              onTap: onFilter,
            ),
          ],
          if (requests > 0 && onRequests != null) ...[
            SizedBox(height: context.space(12)),
            ListCard(
              children: [
                AppRow(
                  onTap: onRequests,
                  leading: const IconTile(AppIcons.warning, warning: true),
                  title: requests == 1 ? context.l10n.n1QuestionIsWaiting : context.l10n.questionsAreWaiting(requests),
                  subtitle: Text(context.l10n.tapToAnswer, style: AppRow.subtitleStyle(context)),
                  end: const RowArrow(),
                ),
              ],
            ),
          ],
        ],
      ],
    );
  }
}
