import 'package:flutter/material.dart';

/// The one app bar for pushed pages, matching the Settings pages: a fixed bar
/// above the content (never inside the scrolling body) with a back arrow and a
/// large bold title that follows the reading direction. Everything else an
/// [AppBar] offers (actions, a leading override, a bottom such as a TabBar)
/// works as usual.
class PageAppBar extends AppBar {
  /// Reserved height of the bar below the status bar: 8 above and 12 below a
  /// 48 px back button, exactly what the Settings pages reserve.
  static const double height = 68;

  PageAppBar({
    super.key,
    required Widget title,
    super.actions,
    super.leading,
    super.bottom,
  }) : super(
          toolbarHeight: height,
          centerTitle: false,
          titleSpacing: 0,
          backgroundColor: Colors.transparent,
          surfaceTintColor: Colors.transparent,
          scrolledUnderElevation: 0,
          title: Builder(
            builder: (context) => DefaultTextStyle.merge(
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w800,
                    letterSpacing: -.4,
                  ),
              child: title,
            ),
          ),
        );
}
