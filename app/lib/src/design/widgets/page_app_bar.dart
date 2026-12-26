import 'package:flutter/material.dart';

import '../theme/style_context.dart';
import '../tokens/design_palette.dart';
import 'page_parts.dart';

/// The one app bar for pushed pages, matching the Settings pages: a fixed bar
/// above the content (never inside the scrolling body) with a back arrow and a
/// bold title that follows the reading direction. Everything else an
/// [AppBar] offers (actions, a leading override, a bottom such as a TabBar)
/// works as usual.
class PageAppBar extends AppBar {
  /// The same as the top of a tab: 12 above a 48 px bar, 8 below.
  static const double height =
      AppMetrics.barTop + AppMetrics.bar + AppMetrics.barBottom;

  /// The bar's middle is this much under the middle of its [height].
  static EdgeInsetsDirectional _drop(bool flush) => EdgeInsetsDirectional.only(
    top: AppMetrics.barTop - (flush ? 0 : AppMetrics.barBottom),
  );

  PageAppBar({
    super.key,
    required Widget title,
    List<Widget>? actions,
    Widget? leading,
    super.bottom,

    /// The body starts with a section's title, which brings its own space.
    bool flush = false,
  }) : super(
          toolbarHeight: flush ? height - AppMetrics.barBottom : height,
          // The arrow itself stands on the page's edge line, its tap area
          // reaches past it.
          leadingWidth: 56,
          automaticallyImplyLeading: false,
          leading: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsetsDirectional.only(start: 4) + _drop(flush),
              child: Center(
                child: leading ??
                    (Navigator.of(context).canPop()
                        ? const BackButton()
                        : const SizedBox.shrink()),
              ),
            ),
          ),
          actions: actions == null
              ? null
              : [
                  for (final a in actions)
                    Padding(
                      padding: const EdgeInsetsDirectional.only(start: 4) + _drop(flush),
                      child: Center(child: a),
                    ),
                ],
          actionsPadding: const EdgeInsetsDirectional.only(
            end: AppMetrics.gutter,
          ),
          centerTitle: false,
          titleSpacing: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Builder(
            builder: (context) => Padding(
              // Without an arrow the title starts on the page's edge line.
              padding: context.insetsDirectional(EdgeInsetsDirectional.only(
                    start: leading == null && !Navigator.of(context).canPop()
                        ? 12
                        : 0,
                  )) +
                  _drop(flush),
              child: DefaultTextStyle.merge(
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontSize: context.text.heading,
                      fontWeight: context.weight(700),
                      letterSpacing: 0,
                      color: context.palette.ink,
                    ),
                child: title,
              ),
            ),
          ),
        );
}
