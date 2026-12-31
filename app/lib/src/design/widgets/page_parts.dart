import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import 'app_chip.dart';
import 'glass_surface.dart';
import 'page_metrics.dart';
import 'page_tiles.dart';
import 'row_parts.dart';

/// The top of a tab: its name, and at most three round buttons.
class PageTop extends StatelessWidget {
  const PageTop({super.key, required this.title, this.leading, this.actions = const []});
  final String title;

  /// Before the name: the logo, on the app's first page.
  final Widget? leading;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: context.metrics.barBottom),
    child: SizedBox(
      height: context.metrics.bar,
      child: Row(
        children: [
          if (leading != null) ...[leading!, SizedBox(width: context.space(10))],
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(
                  context,
                ).textTheme.headlineSmall?.copyWith(fontSize: context.text.title, color: context.palette.ink),
              ),
            ),
          ),
          for (final (i, a) in actions.indexed) ...[if (i > 0) SizedBox(width: context.space(4)), a],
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
        foregroundColor: primary ? p.onSoft : context.style(ColorProps.topBar) ?? p.ink,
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
                  decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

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
            child: Semantics(header: true, child: Text(text, style: styleOf(context))),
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
                  child: Text(more ?? '', style: styleOf(context, color: context.palette.accentText)),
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
  const ListCard({super.key, required this.children, this.inset});
  final List<Widget> children;

  /// How far past a row's start the line begins; past the picture when null.
  final double? inset;

  @override
  Widget build(BuildContext context) {
    final look = context.style(LayoutProps.list);
    final gap = context.space(context.style(SpaceProps.between));
    final apart = look == ListLook.apart;
    final rows = Column(
      mainAxisSize: MainAxisSize.min,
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
      ListLook.plain => Material(type: MaterialType.transparency, child: rows),
    };
  }
}

/// [ListCard] for a list with no end in sight: only the rows in view are
/// built. A sliver.
class SliverListCard extends StatelessWidget {
  const SliverListCard({super.key, required this.itemCount, required this.itemBuilder});
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;

  @override
  Widget build(BuildContext context) {
    final look = context.style(LayoutProps.list);
    final gap = context.space(context.style(SpaceProps.between));
    if (look == ListLook.apart) {
      return SliverList.separated(
        itemCount: itemCount,
        itemBuilder: (context, i) => GlassSurface(child: itemBuilder(context, i)),
        separatorBuilder: (context, _) => SizedBox(height: math.max(gap, context.space(8))),
      );
    }
    final rows = SliverList.separated(
      itemCount: itemCount,
      // Its own ink, or the card would cover the hover.
      itemBuilder: (context, i) => Material(type: MaterialType.transparency, child: itemBuilder(context, i)),
      separatorBuilder: (_, _) => gap > 0
          ? Padding(
              padding: EdgeInsets.only(top: gap),
              child: const RowLine(),
            )
          : const RowLine(),
    );
    return look == ListLook.plain
        ? rows
        : DecoratedSliver(decoration: ThemeChrome.cardDecoration(context), sliver: rows);
  }
}

/// Small choices inside a tab, in one line that scrolls.
class ChoiceChips extends StatelessWidget {
  const ChoiceChips({super.key, required this.labels, required this.selected, required this.onSelected});
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: labels.length,
        separatorBuilder: (_, _) => SizedBox(width: context.space(8)),
        itemBuilder: (context, i) => AppChip(label: labels[i], selected: i == selected, onTap: () => onSelected(i)),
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
        Semantics(header: true, child: Text(title, style: Theme.of(context).textTheme.titleLarge)),
        if (text.isNotEmpty) ...[SizedBox(height: context.space(4)), Text(text, style: AppRow.subtitleStyle(context))],
      ],
    ),
  );
}

/// The button at the end of a sheet, a form or a page, as wide as it: what all of
/// it is for. A page has one; whatever else stands beside it is [quiet].
class WideButton extends StatelessWidget {
  const WideButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.quiet = false,
    this.danger = false,
    this.busy = false,
    this.onward = false,
  });
  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;

  /// The second choice: no fill.
  final bool quiet;

  /// Takes something away.
  final bool danger;

  /// It is on its way: a turning ring for its words, and no second press.
  final bool busy;

  /// It leads into something: an arrow after its words, the way the page reads.
  final bool onward;

  /// How high it is: easy to hit with a thumb, and the largest thing in a form.
  static double heightOf(BuildContext context) => math.max(52, context.style(SizeProps.button));

  @override
  Widget build(BuildContext context) {
    final p = context.palette, scheme = Theme.of(context).colorScheme;
    final size = Size.fromHeight(quiet ? math.max(48, context.style(SizeProps.button)) : heightOf(context));
    final words = Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: context.text.body);
    final text = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
    final content = busy
        ? SizedBox.square(
            dimension: 20,
            child: CircularProgressIndicator(
              strokeWidth: 2,
              color: quiet
                  ? p.accent
                  : danger
                  ? scheme.onError
                  : null,
            ),
          )
        : icon == null && !onward
        ? text
        : Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[Icon(icon, size: context.iconSize(20)), SizedBox(width: context.space(8))],
              Flexible(child: text),
              if (onward) ...[SizedBox(width: context.space(8)), Icon(AppIcons.arrowRight, size: context.iconSize(20))],
            ],
          );
    if (quiet) {
      return TextButton(
        onPressed: busy ? null : onPressed,
        style: TextButton.styleFrom(minimumSize: size, foregroundColor: danger ? p.danger : p.ink, textStyle: words),
        child: content,
      );
    }
    return FilledButton(
      onPressed: busy ? null : onPressed,
      style: FilledButton.styleFrom(
        minimumSize: size,
        textStyle: words,
        backgroundColor: danger ? scheme.error : null,
        foregroundColor: danger ? scheme.onError : null,
      ),
      child: content,
    );
  }
}

/// The app's empty state: what is missing, why, and where to go from here.
class NothingHere extends StatelessWidget {
  const NothingHere({super.key, required this.icon, required this.title, this.text = '', this.below});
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
              IconRings(child: IconTile(icon, size: 64, iconSize: 28)),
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
              if (text.isNotEmpty) Text(text, textAlign: TextAlign.center, style: AppRow.subtitleStyle(context)),
            ],
          ),
        ),
        ?below,
      ],
    );
  }
}
