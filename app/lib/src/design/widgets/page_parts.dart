import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/design_palette.dart';
import 'glass_surface.dart';
import 'page_tiles.dart';
import 'row_parts.dart';

/// The measures every page shares, as they are in the app's own design; in a
/// widget ask for `context.metrics`.
abstract final class AppMetrics {
  static const gutter = 16.0;

  /// The bar at the top of a tab: 12 above it, 8 below.
  static const barTop = 12.0, bar = 48.0, barBottom = 8.0;
  static const field = 48.0;
  static const tap = 44.0;
  static const avatar = 44.0;
  static const rowGap = 12.0;
  static const row = 64.0;
}

/// [AppMetrics] in the theme that is on.
@immutable
class ThemeMetrics {
  const ThemeMetrics(this._context);
  final BuildContext _context;

  double get gutter => _context.space(_context.style(SpaceProps.page));
  double get barTop => _context.space(AppMetrics.barTop);
  double get bar => _context.style(SizeProps.bar);
  double get barBottom => _context.space(AppMetrics.barBottom);
  double get field => _context.style(SizeProps.field);
  double get tap => _context.style(SizeProps.target);
  double get avatar => _context.style(SizeProps.avatar);
  double get rowGap => _context.space(_context.style(SpaceProps.rowGap));
  double get row => _context.style(SizeProps.row);
}

extension ThemeMetricsContext on BuildContext {
  ThemeMetrics get metrics => ThemeMetrics(this);
}

/// The top of a tab: its name, and at most three round buttons.
class PageTop extends StatelessWidget {
  const PageTop({super.key, required this.title, this.actions = const []});
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.metrics.barBottom),
    child: SizedBox(
      height: context.metrics.bar,
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontSize: context.text.title,
                  color: context.palette.ink,
                ),
              ),
            ),
          ),
          for (final (i, a) in actions.indexed) ...[
            if (i > 0) SizedBox(width: context.space(4)),
            a,
          ],
        ],
      ),
    ),
  );
}

/// A round 44 px button of a page's bar. [primary] is the one the page is for.
class RoundAction extends StatelessWidget {
  const RoundAction({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.primary = false,
    this.count = 0,
    this.dot = false,
    this.iconSize = 22,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final bool primary;

  /// A number on the button, for what is unread behind it.
  final int count;

  /// A small mark: something here is not as it was at first.
  final bool dot;
  final double iconSize;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return IconButton(
      tooltip: tooltip,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        fixedSize: Size.square(context.metrics.tap),
        minimumSize: Size.square(context.metrics.tap),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: context.style.shape(context.style(ShapeProps.button)),
        backgroundColor: primary ? p.soft : null,
        foregroundColor: primary
            ? p.onSoft
            : context.style(ColorProps.topBar) ?? p.ink,
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: p.unread,
        textColor: p.onUnread,
        label: Text(countLabel(context, count)),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, size: context.iconSize(iconSize), color: primary ? p.onSoft : p.ink),
            if (dot)
              PositionedDirectional(
                top: -3,
                end: -3,
                child: Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: p.accent,
                    shape: BoxShape.circle,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// [n] in the digits of the page's language; more than 99 is "99+".
String countLabel(BuildContext context, int n) =>
    localDigits(context, n > 99 ? '99+' : '$n');

/// [text] with the digits of the page's language.
String localDigits(BuildContext context, String text) =>
    Localizations.localeOf(context).languageCode == 'fa'
    ? persianDigits(text)
    : text;

String persianDigits(String text) => text.replaceAllMapped(
  RegExp('[0-9]'),
  (m) => String.fromCharCode(0x06F0 + int.parse(m[0]!)),
);

/// The name of a part of a page, with a quiet way to the rest of it.
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.more, this.onMore});
  final String text;
  final String? more;
  final VoidCallback? onMore;

  /// How a section is named wherever it stands: never in capitals.
  static TextStyle styleOf(BuildContext context, {Color? color}) => TextStyle(
    fontSize: context.text.label,
    fontWeight: context.weight(600),
    height: 1.55,
    color: color ?? context.palette.secondary,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(4, 16, 4, 6)),
      child: Row(
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(text, style: styleOf(context)),
            ),
          ),
          if (onMore != null)
            Semantics(
              button: true,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onMore,
                // The words stand on the title's line; the tap reaches past it.
                child: Padding(
                  padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 24)),
                  child: Text(
                    more ?? '',
                    style: styleOf(context, color: context.palette.accentText),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Rows that belong together: in one card with a line between them, set in past
/// the picture, or as the theme holds a list together.
class ListCard extends StatelessWidget {
  const ListCard({
    super.key,
    required this.children,
    this.inset,
  });
  final List<Widget> children;

  /// How far past a row's start the line begins; past the picture when null.
  final double? inset;

  @override
  Widget build(BuildContext context) {
    final look = context.style(LayoutProps.list);
    final gap = context.space(context.style(SpaceProps.between));
    final apart = look == ListLook.apart;
    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) ...[
            if (apart)
              SizedBox(height: math.max(gap, context.space(8)))
            else ...[
              if (gap > 0) SizedBox(height: gap),
              RowLine(inset: inset),
            ],
          ],
          apart ? GlassSurface(child: c) : c,
        ],
      ],
    );
    return switch (look) {
      ListLook.joined => GlassSurface(child: rows),
      ListLook.apart => rows,
      ListLook.plain => Material(
        type: MaterialType.transparency,
        child: rows,
      ),
    };
  }
}

/// [ListCard] for a list with no end in sight: only the rows in view are
/// built. A sliver.
class SliverListCard extends StatelessWidget {
  const SliverListCard({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
  });
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final look = context.style(LayoutProps.list);
    final gap = context.space(context.style(SpaceProps.between));
    if (look == ListLook.apart) {
      return SliverList.separated(
        itemCount: itemCount,
        itemBuilder: (context, i) =>
            GlassSurface(child: itemBuilder(context, i)),
        separatorBuilder: (context, _) =>
            SizedBox(height: math.max(gap, context.space(8))),
      );
    }
    final rows = SliverList.separated(
      itemCount: itemCount,
      // Its own ink, or the card would cover the hover.
      itemBuilder: (context, i) => Material(
        type: MaterialType.transparency,
        child: itemBuilder(context, i),
      ),
      separatorBuilder: (_, _) => gap > 0
          ? Padding(
              padding: EdgeInsets.only(top: gap),
              child: const RowLine(),
            )
          : const RowLine(),
    );
    return look == ListLook.plain
        ? rows
        : DecoratedSliver(
            decoration: ThemeChrome.cardDecoration(context),
            sliver: rows,
          );
  }
}

/// Small choices inside a tab, in one line that scrolls.
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({
    super.key,
    required this.labels,
    required this.selected,
    required this.onSelected,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => SizedBox(width: context.space(8)),
        itemBuilder: (context, i) {
          final on = i == selected;
          return Semantics(
            button: true,
            selected: on,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onSelected(i),
              child: Center(
                child: Container(
                  height: 32,
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 12)),
                  decoration: ShapeDecoration(
                    color: on
                        ? p.soft
                        : context.style(ShapeProps.chipLine) > 0
                        ? null
                        : p.ask,
                    shape: context.style.shape(
                      context.style(ShapeProps.chip),
                      side: context.style.line(
                        ShapeProps.chipLine,
                        color: on ? p.soft : p.outline,
                      ),
                    ),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: context.text.label,
                        fontWeight: on ? context.weight(700) : FontWeight.w400,
                        color: on ? p.onSoft : p.ink,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// The top of a sheet: its name, and a line on what it is for.
class SheetTitle extends StatelessWidget {
  const SheetTitle(this.title, {super.key, this.text = ''});
  final String title, text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(4, 4, 4, 12)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (text.isNotEmpty) ...[
          SizedBox(height: context.space(4)),
          Text(text, style: AppRow.subtitleStyle(context)),
        ],
      ],
    ),
  );
}

/// The button at the end of a sheet or a page, as wide as it.
class WideButton extends StatelessWidget {
  const WideButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.quiet = false,
  });
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// The second choice: no fill.
  final bool quiet;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final style = TextButton.styleFrom(
      minimumSize: Size.fromHeight(
        math.max(48, context.style(SizeProps.button)),
      ),
      backgroundColor: quiet ? null : p.soft,
      foregroundColor: quiet ? p.ink : p.onSoft,
      shape: context.style.shape(
        context.style(ShapeProps.button),
        side: context.style.line(ShapeProps.buttonLine),
      ),
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontSize: context.text.body),
    );
    return icon == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon!, size: context.iconSize(20)),
            label: Text(label),
          );
  }
}

/// The app's empty state: what is missing, why, and where to go from here.
class NothingHere extends StatelessWidget {
  const NothingHere({
    super.key,
    required this.icon,
    required this.title,
    this.text = '',
    this.below,
  });
  final IconData icon;
  final String title, text;
  final Widget? below;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Column(
      children: [
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(24, 56, 24, 20)),
          child: Column(
            children: [
              IconTile(icon, size: 64, iconSize: 28),
              SizedBox(height: context.space(14)),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: context.text.heading,
                  fontWeight: context.weight(700),
                  height: 1.5,
                  color: p.ink,
                ),
              ),
              if (text.isNotEmpty)
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: AppRow.subtitleStyle(context),
                ),
            ],
          ),
        ),
        ?below,
      ],
    );
  }
}
