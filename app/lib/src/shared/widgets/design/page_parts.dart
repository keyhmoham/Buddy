import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_shape.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/design_palette.dart';
import '../glass_surface.dart';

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

class RowLine extends StatelessWidget {
  const RowLine({super.key, this.inset = AppMetrics.avatar + AppMetrics.rowGap});
  final double inset;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 0,
    child: OverflowBox(
      maxHeight: 1,
      child: Padding(
        padding: EdgeInsetsDirectional.only(start: 12 + inset, end: 12),
        child: ColoredBox(
          color: context.palette.divider,
          child: const SizedBox(height: 1, width: double.infinity),
        ),
      ),
    ),
  );
}

/// The app's one row: a picture, a name with a line under it, and at its end a
/// time, a button or an arrow.
class AppRow extends StatelessWidget {
  const AppRow({
    super.key,
    required this.title,
    this.titleColor,
    this.titleSpan,
    this.titleDirection,
    this.titleLines = 1,
    this.leading,
    this.mark,
    this.subtitle,
    this.end,
    this.time = '',
    this.count = 0,
    this.onTap,
    this.onLongPress,
    this.minHeight = AppMetrics.row,
  });

  final String title;
  final Color? titleColor;

  /// [title] with some of its words marked.
  final InlineSpan? titleSpan;
  final TextDirection? titleDirection;
  final int titleLines;
  final Widget? leading;

  /// Right after the name: a tick, a tag.
  final Widget? mark;
  final Widget? subtitle;

  /// A button or an arrow; it stands in the middle of the row.
  final Widget? end;

  /// When it happened, on the name's line, with what is unread under it.
  final String time;
  final int count;
  final VoidCallback? onTap, onLongPress;
  final double minHeight;

  /// The look of the line under a name.
  static TextStyle subtitleStyle(BuildContext context) => TextStyle(
    fontSize: AppText.label,
    height: 1.55,
    color: context.palette.secondary,
  );

  static TextStyle titleStyle(BuildContext context) => TextStyle(
    fontSize: AppText.body,
    height: 1.55,
    fontWeight: FontWeight.w600,
    color: context.palette.ink,
  );

  @override
  Widget build(BuildContext context) {
    final style = titleStyle(context).copyWith(color: titleColor);
    final name = titleSpan == null
        ? Text(title, textDirection: titleDirection, maxLines: titleLines, overflow: TextOverflow.ellipsis, style: style)
        : Text.rich(
            titleSpan!,
            textDirection: titleDirection,
            maxLines: titleLines,
            overflow: TextOverflow.ellipsis,
            style: style,
          );
    return InkWell(
      onTap: onTap,
      onLongPress: onLongPress,
      child: ConstrainedBox(
        constraints: BoxConstraints(minHeight: minHeight),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Row(
            children: [
              if (leading != null) ...[
                leading!,
                const SizedBox(width: AppMetrics.rowGap),
              ],
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: name),
                          if (mark != null) ...[const SizedBox(width: 5), mark!],
                        ],
                      ),
                      if (subtitle != null) ...[
                        const SizedBox(height: 1),
                        subtitle!,
                      ],
                    ],
                  ),
                ),
              ),
              if (time.isNotEmpty || count > 0) ...[
                const SizedBox(width: AppMetrics.rowGap),
                RowEnd(time: time, count: count),
              ],
              if (end != null) ...[
                const SizedBox(width: AppMetrics.rowGap),
                end!,
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// A row's time, and the number of new messages under it.
class RowEnd extends StatelessWidget {
  const RowEnd({super.key, required this.time, this.count = 0, this.marks});
  final String time;
  final int count;

  /// Before the time: muted, pinned.
  final Widget? marks;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return SizedBox(
      height: 44,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?marks,
              Text(
                time,
                style: TextStyle(
                  fontSize: AppText.label,
                  height: 1.55,
                  color: p.muted,
                ),
              ),
            ],
          ),
          if (count > 0) ...[
            const SizedBox(height: 3),
            UnreadCount(count),
          ],
        ],
      ),
    );
  }
}

class UnreadCount extends StatelessWidget {
  const UnreadCount(this.count, {super.key});
  final int count;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      height: 20,
      constraints: const BoxConstraints(minWidth: 20),
      padding: const EdgeInsets.symmetric(horizontal: 6),
      decoration: BoxDecoration(
        color: p.unread,
        borderRadius: BorderRadius.circular(10),
      ),
      child: Center(
        widthFactor: 1,
        child: Text(
          countLabel(context, count),
          style: TextStyle(
            fontSize: AppText.small,
            height: 1.2,
            fontWeight: FontWeight.w700,
            color: p.onUnread,
          ),
        ),
      ),
    );
  }
}

/// The quiet button at the end of a row, for something a tap on the row does
/// not do: join, follow, get.
class RowButton extends StatelessWidget {
  const RowButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.busy = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final bool busy;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return TextButton(
      onPressed: busy ? null : onPressed,
      style: TextButton.styleFrom(
        backgroundColor: p.soft,
        foregroundColor: p.onSoft,
        disabledBackgroundColor: p.soft,
        disabledForegroundColor: p.onSoft,
        minimumSize: const Size(44, 36),
        padding: const EdgeInsets.symmetric(horizontal: 14),
        // The colour is 36 high, the tap 48.
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: const StadiumBorder(),
        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(
          fontSize: AppText.label,
          fontWeight: FontWeight.w600,
        ),
      ),
      child: busy
          ? SizedBox.square(
              dimension: 16,
              child: CircularProgressIndicator(strokeWidth: 2, color: p.onSoft),
            )
          : Text(label, maxLines: 1),
    );
  }
}

/// The arrow of a row that leads to another page.
class RowArrow extends StatelessWidget {
  const RowArrow({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) =>
      Icon(AppIcons.chevronForward, size: size, color: context.palette.muted);
}

/// An icon on a soft square, where a row has no picture.
class IconTile extends StatelessWidget {
  const IconTile(
    this.icon, {
    super.key,
    this.size = 44,
    this.iconSize = 20,
    this.warning = false,
  });
  final IconData icon;
  final double size, iconSize;
  final bool warning;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: warning ? p.warningSoft : p.soft,
        borderRadius: BorderRadius.circular(
          size >= 60 ? AppShape.inner : (size * .32).roundToDouble(),
        ),
      ),
      child: Icon(
        icon,
        size: iconSize,
        color: warning ? p.onWarningSoft : p.onSoft,
      ),
    );
  }
}

/// A letter in place of a missing picture.
class LetterTile extends StatelessWidget {
  const LetterTile(this.text, {super.key, this.size = AppMetrics.avatar});
  final String text;
  final double size;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: p.avatar,
        borderRadius: BorderRadius.circular((size * .32).roundToDouble()),
      ),
      child: Text(
        text.trim().isEmpty ? '?' : text.trim().characters.first.toUpperCase(),
        style: TextStyle(
          fontSize: size >= 36
              ? AppText.lead * math.max(1, size / 60)
              : size * .42,
          fontWeight: FontWeight.w700,
          color: p.onAvatar,
        ),
      ),
    );
  }
}

/// A tick after a name the network has checked.
class VerifiedMark extends StatelessWidget {
  const VerifiedMark({super.key, required this.label});
  final String label;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      label: label,
      child: Container(
        width: 14,
        height: 14,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: p.accent, shape: BoxShape.circle),
        child: Icon(AppIcons.check, size: 11, color: p.card),
      ),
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

/// A place to go, as a white tile with its icon.
class PlaceTile extends StatelessWidget {
  const PlaceTile({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
  });
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    child: GlassSurface(
      borderRadius: BorderRadius.circular(AppShape.inner),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 56),
        child: Padding(
          // Room for the longest name on one line of a phone.
          padding: const EdgeInsetsDirectional.only(start: 12, end: 6),
          child: Row(
            children: [
              IconTile(icon, size: 36),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  label,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.titleStyle(context).copyWith(height: 1.25),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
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
