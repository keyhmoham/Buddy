import 'package:flutter/material.dart';

import '../../core/theme/app_text.dart';

/// The one app bar for pushed pages, matching the Settings pages: a fixed bar
/// above the content (never inside the scrolling body) with a back arrow and a
/// bold title that follows the reading direction. Everything else an
/// [AppBar] offers (actions, a leading override, a bottom such as a TabBar)
/// works as usual.
class PageAppBar extends AppBar {
  /// Reserved height of the bar below the status bar: 8 above and 12 below a
  /// 48 px back button, exactly what the Settings pages reserve.
  static const double height = 68;
  static const double _inset = 12;

  PageAppBar({
    super.key,
    required Widget title,
    super.actions,
    Widget? leading,
    super.bottom,
  }) : super(
          toolbarHeight: height,
          // Same inset as the Settings pages: the back arrow sits 12 px
          // further in than AppBar's default, and the title follows it.
          leadingWidth: 56 + _inset,
          automaticallyImplyLeading: false,
          leading: Builder(
            builder: (context) => Padding(
              padding: const EdgeInsetsDirectional.only(start: _inset),
              child: leading ??
                  (Navigator.of(context).canPop()
                      ? const BackButton()
                      : const SizedBox.shrink()),
            ),
          ),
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
                    fontSize: AppText.heading,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0,
                  ),
              child: title,
            ),
          ),
        );
}
