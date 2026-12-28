import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/props/props.dart';
import '../theme/theme_chrome.dart';
import '../tokens/app_icons.dart';
import 'page_metrics.dart';

class RowLine extends StatelessWidget {
  const RowLine({super.key, this.inset});

  /// How far past the start of a row it begins; past the picture when null.
  final double? inset;

  @override
  Widget build(BuildContext context) {
    if (!context.style(LayoutProps.dividers)) return const SizedBox.shrink();
    final side = context.space(context.style(SpaceProps.row));
    final past = inset ?? context.metrics.avatar + context.metrics.rowGap;
    return SizedBox(
      height: 0,
      child: OverflowBox(
        maxHeight: 1,
        child: Padding(
          padding: EdgeInsetsDirectional.only(start: side + past, end: side),
          child: ColoredBox(
            color: context.palette.divider,
            child: const SizedBox(height: 1, width: double.infinity),
          ),
        ),
      ),
    );
  }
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
    this.minHeight,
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
  final double? minHeight;

  /// The look of the line under a name.
  static TextStyle subtitleStyle(BuildContext context) => TextStyle(
    fontSize: context.text.label,
    height: context.style(TextProps.rowLine),
    color: context.palette.secondary,
  );

  static TextStyle titleStyle(BuildContext context) => TextStyle(
    fontSize: context.text.body,
    height: context.style(TextProps.rowLine),
    fontWeight: fontWeight(context.style(TextProps.strongWeight)),
    color: context.palette.ink,
  );

  @override
  Widget build(BuildContext context) {
    final style = titleStyle(context).copyWith(color: titleColor);
    final name = titleSpan == null
        ? Text(
            title,
            textDirection: titleDirection,
            maxLines: titleLines,
            overflow: TextOverflow.ellipsis,
            style: style,
          )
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
        constraints: BoxConstraints(minHeight: minHeight ?? context.metrics.row),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: context.space(context.style(SpaceProps.row))),
          child: Row(
            children: [
              if (leading != null) ...[leading!, SizedBox(width: context.metrics.rowGap)],
              Expanded(
                child: Padding(
                  padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(child: name),
                          if (mark != null) ...[SizedBox(width: context.space(5)), mark!],
                        ],
                      ),
                      if (subtitle != null) ...[SizedBox(height: context.space(1)), subtitle!],
                    ],
                  ),
                ),
              ),
              if (time.isNotEmpty || count > 0) ...[
                SizedBox(width: context.metrics.rowGap),
                RowEnd(time: time, count: count),
              ],
              if (end != null) ...[SizedBox(width: context.metrics.rowGap), end!],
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
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 44),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              ?marks,
              Text(
                time,
                style: TextStyle(fontSize: context.text.label, height: 1.55, color: p.muted),
              ),
            ],
          ),
          if (count > 0) ...[SizedBox(height: context.space(3)), UnreadCount(count)],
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
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
      decoration: ShapeDecoration(color: p.unread, shape: context.style.shapeOf(context.corners(10))),
      child: Center(
        widthFactor: 1,
        child: Text(
          countLabel(context, count),
          style: TextStyle(
            fontSize: context.text.small,
            height: 1.2,
            fontWeight: context.weight(700),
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
  const RowButton({super.key, required this.label, required this.onPressed, this.busy = false});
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
        padding: context.insets(const EdgeInsets.symmetric(horizontal: 14)),
        // The colour is 36 high, the tap 48.
        tapTargetSize: MaterialTapTargetSize.padded,
        visualDensity: VisualDensity.standard,
        shape: context.style.shape(context.style(ShapeProps.button), side: context.style.line(ShapeProps.buttonLine)),
        textStyle: Theme.of(
          context,
        ).textTheme.labelLarge?.copyWith(fontSize: context.text.label, fontWeight: context.weight(600)),
      ),
      child: busy
          ? SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: p.onSoft))
          : Text(label, maxLines: 1),
    );
  }
}

/// Whether a row is chosen, where several can be.
class RowTick extends StatelessWidget {
  const RowTick({super.key, required this.on});
  final bool on;

  @override
  Widget build(BuildContext context) => Semantics(
    checked: on,
    child: Icon(
      on ? AppIcons.circleCheck : AppIcons.circle,
      size: context.iconSize(22),
      color: on ? context.palette.accentText : context.palette.muted,
    ),
  );
}

/// The arrow of a row that leads to another page.
class RowArrow extends StatelessWidget {
  const RowArrow({super.key, this.size = 18});
  final double size;

  @override
  Widget build(BuildContext context) =>
      Icon(AppIcons.chevronForward, size: context.iconSize(size), color: context.palette.muted);
}
