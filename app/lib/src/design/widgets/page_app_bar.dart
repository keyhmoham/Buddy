import 'package:flutter/material.dart';

import '../theme/style_context.dart';
import '../customization/app_style.dart';
import 'page_metrics.dart';

/// The one app bar for pushed pages, matching the Settings pages: a fixed bar
/// above the content (never inside the scrolling body) with a back arrow and a
/// bold title that follows the reading direction. Everything else an
/// [AppBar] offers (actions, a leading override, a bottom such as a TabBar)
/// works as usual.
///
/// Its height is the theme's, see `AppBarTheme.toolbarHeight`: the same as the
/// top of a tab.
class PageAppBar extends AppBar {
  PageAppBar({
    super.key,
    required Widget title,
    List<Widget>? actions,
    Widget? leading,
    super.bottom,

    /// Set to the page's own context when its body starts with a section's
    /// title, which brings the space under the bar itself.
    BuildContext? flushIn,
  }) : super(
         toolbarHeight: flushIn == null
             ? null
             : flushIn.metrics.barTop + flushIn.metrics.bar,
         // The arrow itself stands on the page's edge line, its tap area
         // reaches past it.
         leadingWidth: 56,
         automaticallyImplyLeading: false,
         leading: _Dropped(
           flush: flushIn != null,
           start: 4,
           child: Center(
             child:
                 leading ??
                 Builder(
                   builder: (context) => Navigator.of(context).canPop()
                       ? const BackButton()
                       : const SizedBox.shrink(),
                 ),
           ),
         ),
         actions: actions == null
             ? null
             : [
                 for (final (i, a) in actions.indexed)
                   _Dropped(
                     flush: flushIn != null,
                     start: 4,
                     last: i == actions.length - 1,
                     child: Center(child: a),
                   ),
               ],
         titleSpacing: 0,
         backgroundColor: Colors.transparent,
         surfaceTintColor: Colors.transparent,
         scrolledUnderElevation: 0,
         title: Builder(
           builder: (context) => _Dropped(
             flush: flushIn != null,
             // Without an arrow the title starts on the page's edge line.
             start: leading == null && !Navigator.of(context).canPop() ? 12 : 0,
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

/// A part of the bar. Its middle is lower than the middle of the bar: there is
/// more space above it than below.
class _Dropped extends StatelessWidget {
  const _Dropped({
    required this.flush,
    required this.start,
    this.last = false,
    required this.child,
  });
  final bool flush;
  final double start;

  /// At the edge of the page.
  final bool last;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsetsDirectional.only(
      top: context.metrics.barTop - (flush ? 0 : context.metrics.barBottom),
      start: context.space(start),
      end: last ? context.metrics.gutter : 0,
    ),
    child: child,
  );
}
