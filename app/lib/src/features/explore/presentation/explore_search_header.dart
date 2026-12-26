import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/design_palette.dart';
import '../../../design/widgets/app_sheet.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/soft_search_field.dart';
import '../../../shared/app_dependencies.dart';
import '../../messengers/presentation/found/network_results.dart';
import 'explore_search.dart';

/// What stays at the top of Explore: the field, and while something is being
/// searched the filter, Cancel, and the tabs under them.
class ExploreSearchHeader extends StatefulWidget {
  const ExploreSearchHeader({
    super.key,
    required this.controller,
    required this.dependencies,
    this.focusNode,
    this.title,
  });

  final ExploreSearchController controller;
  final AppDependencies dependencies;
  final FocusNode? focusNode;

  /// Shown above the field while nothing is being searched.
  final Widget? title;

  @override
  State<ExploreSearchHeader> createState() => _ExploreSearchHeaderState();
}

class _ExploreSearchHeaderState extends State<ExploreSearchHeader> {
  final _field = TextEditingController();
  // Keeps the field's text and focus when the page swaps between its resting
  // layout and the results.
  final _pillKey = GlobalKey();
  late final FocusNode _focus = widget.focusNode ?? FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_sync);
    _focus.addListener(_focused);
  }

  @override
  void dispose() {
    widget.controller.removeListener(_sync);
    _focus.removeListener(_focused);
    _field.dispose();
    if (widget.focusNode == null) _focus.dispose();
    super.dispose();
  }

  void _focused() {
    if (_focus.hasFocus) widget.controller.open();
  }

  /// Keeps the field in step when the page clears the search itself.
  void _sync() {
    if (_field.text != widget.controller.query) {
      _field.text = widget.controller.query;
    }
    if (mounted) setState(() {});
  }

  void _cancel() {
    _focus.unfocus();
    widget.controller.clear();
    _field.clear();
  }

  @override
  Widget build(BuildContext context) {
    widget.controller.persian =
        Localizations.localeOf(context).languageCode == 'fa';
    final c = widget.controller;
    final net = c.network;
    final field = KeyedSubtree(key: _pillKey, child: _pill(context));
    if (!c.active) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          ?widget.title,
          Row(children: [Expanded(child: field)]),
        ],
      );
    }
    final p = context.palette;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(child: field),
            SizedBox(width: context.space(2)),
            if (net != null && net.sources.isNotEmpty) ...[
              RoundAction(
                icon: AppIcons.filter,
                tooltip: inlineText(
                  context,
                  'Where to search',
                  'کجا جستجو شود',
                ),
                dot: net.chosen,
                onPressed: () => unawaited(
                  showAppSheet<void>(
                    context,
                    SourcesSheet(
                      search: net,
                      dependencies: widget.dependencies,
                    ),
                  ),
                ),
              ),
              SizedBox(width: context.space(2)),
            ],
            TextButton(
              onPressed: _cancel,
              style: TextButton.styleFrom(
                foregroundColor: p.accentText,
                padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                minimumSize: const Size(44, 44),
                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
                  fontSize: context.text.body,
                  fontWeight: context.weight(600),
                ),
              ),
              child: Text(inlineText(context, 'Cancel', 'انصراف')),
            ),
          ],
        ),
        SizedBox(height: context.space(4)),
        SegmentedTabBar(
          key: const ValueKey('explore-scopes'),
          labels: [
            for (final s in ExploreScope.values) exploreScopeLabel(context, s),
          ],
          selectedIndex: c.scope.index,
          onTap: (i) => c.setScope(ExploreScope.values[i]),
          width: double.infinity,
        ),
        // The search is under way: a thin line, so nothing on the page moves.
        SizedBox(
          height: 4,
          child: Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(18, 1, 18, 1)),
            child: c.loading || (net?.busy ?? false)
                ? const LinearProgressIndicator(
                    key: ValueKey('explore-progress'),
                    minHeight: 2,
                  )
                : null,
          ),
        ),
      ],
    );
  }

  /// The app's own search field, the one Chats and the Store have.
  Widget _pill(BuildContext context) {
    final c = widget.controller;
    return SoftSearchField(
      key: const ValueKey('explore-search-field'),
      controller: _field,
      focusNode: _focus,
      textInputAction: TextInputAction.search,
      onChanged: c.setQuery,
      onSubmitted: (_) => c.submit(),
      hintText: inlineText(
        context,
        'Search or ask Buddy',
        'جستجو یا پرسش از بادی',
      ),
      trailing: c.query.isNotEmpty
          ? RoundAction(
              icon: AppIcons.close,
              iconSize: context.iconSize(20),
              tooltip: inlineText(context, 'Clear', 'پاک کردن'),
              onPressed: () {
                c.setQuery('');
                _field.clear();
              },
            )
          : null,
    );
  }
}
