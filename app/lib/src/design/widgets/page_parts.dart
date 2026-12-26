
import 'package:flutter/material.dart';

import '../tokens/app_shape.dart';
import '../tokens/app_text.dart';
import '../tokens/design_palette.dart';
import 'glass_surface.dart';
import 'page_tiles.dart';
import 'row_parts.dart';

/// The measures every page shares.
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

/// The top of a tab: its name, and at most three round buttons.
class PageTop extends StatelessWidget {
  const PageTop({super.key, required this.title, this.actions = const []});
  final String title;
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: AppMetrics.barBottom),
    child: SizedBox(
      height: AppMetrics.bar,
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
                  fontSize: AppText.title,
                  color: context.palette.ink,
                ),
              ),
            ),
          ),
          for (final (i, a) in actions.indexed) ...[
            if (i > 0) const SizedBox(width: 4),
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
        fixedSize: const Size.square(AppMetrics.tap),
        minimumSize: const Size.square(AppMetrics.tap),
        padding: EdgeInsets.zero,
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        shape: const CircleBorder(),
        backgroundColor: primary ? p.soft : null,
        foregroundColor: primary ? p.onSoft : p.ink,
      ),
      icon: Badge(
        isLabelVisible: count > 0,
        backgroundColor: p.unread,
        textColor: p.onUnread,
        label: Text(countLabel(context, count)),
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Icon(icon, size: iconSize, color: primary ? p.onSoft : p.ink),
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
    fontSize: AppText.label,
    fontWeight: FontWeight.w600,
    height: 1.55,
    color: color ?? context.palette.secondary,
  );

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 16, 4, 6),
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
                  padding: const EdgeInsetsDirectional.only(start: 24),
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

/// One card of rows with a line between them, set in past the picture.
class ListCard extends StatelessWidget {
  const ListCard({
    super.key,
    required this.children,
    this.inset = AppMetrics.avatar + AppMetrics.rowGap,
  });
  final List<Widget> children;

  /// How far past a row's start the line begins.
  final double inset;

  @override
  Widget build(BuildContext context) => GlassSurface(
    borderRadius: BorderRadius.circular(AppShape.inner),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (i, c) in children.indexed) ...[
          if (i > 0) RowLine(inset: inset),
          c,
        ],
      ],
    ),
  );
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
        separatorBuilder: (_, _) => const SizedBox(width: 8),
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
                  padding: const EdgeInsets.symmetric(horizontal: 12),
                  decoration: BoxDecoration(
                    color: on ? p.soft : null,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: on ? p.soft : p.outline),
                  ),
                  child: Center(
                    widthFactor: 1,
                    child: Text(
                      labels[i],
                      style: TextStyle(
                        fontSize: AppText.label,
                        fontWeight: on ? FontWeight.w700 : FontWeight.w400,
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
    padding: const EdgeInsets.fromLTRB(4, 4, 4, 12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: Theme.of(context).textTheme.titleLarge),
        ),
        if (text.isNotEmpty) ...[
          const SizedBox(height: 4),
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
      minimumSize: const Size.fromHeight(48),
      backgroundColor: quiet ? null : p.soft,
      foregroundColor: quiet ? p.ink : p.onSoft,
      shape: const StadiumBorder(),
      textStyle: Theme.of(
        context,
      ).textTheme.labelLarge?.copyWith(fontSize: AppText.body),
    );
    return icon == null
        ? TextButton(onPressed: onPressed, style: style, child: Text(label))
        : TextButton.icon(
            onPressed: onPressed,
            style: style,
            icon: Icon(icon!, size: 20),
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
          padding: const EdgeInsets.fromLTRB(24, 56, 24, 20),
          child: Column(
            children: [
              IconTile(icon, size: 64, iconSize: 28),
              const SizedBox(height: 14),
              Text(
                title,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: AppText.heading,
                  fontWeight: FontWeight.w700,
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
