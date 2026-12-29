import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/customization/app_style.dart';
import '../../design/theme/theme_chrome.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_roles.dart';
import '../../design/widgets/app_inputs.dart';
import '../../design/widgets/glass_surface.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import 'console_tone.dart';

/// A key figure. [progress] adds a thin meter under the value, [footer] any
/// small visual (a sparkline, a stacked bar). [tone] colours what stands beside
/// the figure, never the figure itself, which has to be read.
class ConsoleFigure extends StatelessWidget {
  const ConsoleFigure({
    super.key,
    required this.label,
    required this.value,
    this.hint,
    this.icon,
    this.onTap,
    this.tone,
    this.progress,
    this.footer,
  });

  final String label;
  final String value;
  final String? hint;
  final IconData? icon;
  final VoidCallback? onTap;
  final Color? tone;
  final double? progress;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final accent = tone ?? Theme.of(context).colorScheme.primary;
    return GlassSurface(
      onTap: onTap,
      child: Padding(
        padding: context.insets(const EdgeInsets.all(16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.iconSize(18), color: accent),
                  SizedBox(width: context.space(8)),
                ],
                Expanded(
                  child: Text(
                    context.l10n.dataLoose(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.subtitleStyle(context),
                  ),
                ),
                if (onTap != null) Icon(AppIcons.chevronForward, size: context.iconSize(16), color: p.muted),
              ],
            ),
            SizedBox(height: context.space(6)),
            // Live values cross-fade in place instead of re-rendering the card.
            AnimatedSwitcher(
              duration: context.motion(260),
              layoutBuilder: (current, previous) =>
                  Stack(alignment: AlignmentDirectional.centerStart, children: [...previous, ?current]),
              child: Text(
                context.l10n.dataLoose(value),
                key: ValueKey(value),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: context.text.title,
                  height: 1.2,
                  color: p.ink,
                  fontWeight: context.weight(700),
                ),
              ),
            ),
            if (progress != null) ...[
              SizedBox(height: context.space(8)),
              AppMeter(value: progress!, color: accent, height: 6),
            ],
            if (hint != null && hint!.isNotEmpty) ...[
              SizedBox(height: context.space(4)),
              Text(
                context.l10n.dataLoose(hint!),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(height: 1.35, fontSize: context.text.small, color: p.secondary),
              ),
            ],
            if (footer != null) ...[SizedBox(height: context.space(12)), footer!],
          ],
        ),
      ),
    );
  }
}

/// The name of a part of a page, what it is about, and what can be done with
/// all of it. It stands above the part, as everywhere in the app.
class ConsoleTitle extends StatelessWidget {
  const ConsoleTitle(this.title, {super.key, this.subtitle, this.trailing, this.more, this.onMore});
  final String title;
  final String? subtitle;
  final Widget? trailing;

  /// Where the rest of it is, as words at the end of the line.
  final String? more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 6)),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Semantics(header: true, child: Text(context.l10n.dataLoose(title), style: SectionTitle.styleOf(context))),
              if (subtitle case final about? when about.isNotEmpty)
                Text(
                  context.l10n.dataLoose(about),
                  style: TextStyle(color: context.palette.secondary, fontSize: context.text.small, height: 1.4),
                ),
            ],
          ),
        ),
        if (onMore != null)
          Semantics(
            button: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onMore,
              child: Padding(
                padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 24)),
                child: Text(more ?? '', style: SectionTitle.styleOf(context, color: context.palette.accentText)),
              ),
            ),
          ),
        if (trailing != null) ...[SizedBox(width: context.space(12)), trailing!],
      ],
    ),
  );
}

/// A part of a page in its own card, under its name.
class ConsoleSection extends StatelessWidget {
  const ConsoleSection({
    super.key,
    required this.title,
    required this.child,
    this.subtitle,
    this.trailing,
    this.more,
    this.onMore,
    this.fill = false,
  });

  /// Whether the card takes all the height it is given, so cards side by side
  /// end at the same line (set by [ConsoleGrid] when it puts them in a row).
  final bool fill;
  final String title;
  final String? subtitle;
  final Widget? trailing;
  final String? more;
  final VoidCallback? onMore;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final card = GlassSurface(
      child: Padding(padding: context.insets(const EdgeInsets.all(16)), child: child),
    );
    Widget column(bool grow) => Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsoleTitle(title, subtitle: subtitle, trailing: trailing, more: more, onMore: onMore),
        if (grow) Expanded(child: card) else card,
      ],
    );
    if (!fill) return column(false);
    // Measured first at its own height, then given the row's.
    return LayoutBuilder(builder: (context, constraints) => column(constraints.hasBoundedHeight));
  }
}

/// The state of the whole page in one sentence, with a chart of it at the end.
class ConsoleSummary extends StatelessWidget {
  const ConsoleSummary({
    super.key,
    required this.title,
    required this.message,
    this.visual,
    this.actions = const [],
    this.tone,
  });
  final String title;
  final String message;
  final Widget? visual;
  final List<Widget> actions;
  final Color? tone;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final background = tone == null
        ? ThemeRoles.selectedFill(context)
        : Color.alphaBlend(tone!.withValues(alpha: .14), scheme.surface);
    final ink = tone == null ? ThemeRoles.selectedInk(context) : scheme.onSurface;
    return Container(
      padding: context.insets(const EdgeInsets.all(20)),
      decoration: ShapeDecoration(color: background, shape: context.style.shape(AppShape.innerOf(context))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  context.l10n.dataLoose(title),
                  style: TextStyle(
                    color: ink,
                    fontSize: context.text.title,
                    height: 1.2,
                    fontWeight: context.weight(700),
                  ),
                ),
                SizedBox(height: context.space(4)),
                Text(
                  context.l10n.dataLoose(message),
                  style: TextStyle(color: ink, fontSize: context.text.label, height: 1.4),
                ),
                if (actions.isNotEmpty) ...[
                  SizedBox(height: context.space(12)),
                  Wrap(spacing: context.space(8), runSpacing: context.space(8), children: actions),
                ],
              ],
            ),
          ),
          if (visual != null) ...[
            SizedBox(width: context.space(16)),
            SizedBox.square(dimension: 104, child: FittedBox(child: visual)),
          ],
        ],
      ),
    );
  }
}

/// How something is doing, as words beside a dot in the colour of it.
class ConsoleStatusText extends StatelessWidget {
  const ConsoleStatusText(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) {
    final word = status.toLowerCase().replaceAll('_', ' ').trim();
    final label = word.isEmpty ? 'unknown' : word;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: statusColor(context, statusTone(word)), shape: BoxShape.circle),
        ),
        SizedBox(width: context.space(6)),
        Flexible(
          child: Text(
            context.l10n.dataLoose('${label[0].toUpperCase()}${label.substring(1)}'),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: context.palette.ink,
              fontSize: context.text.small,
              height: 1.4,
              fontWeight: context.weight(600),
            ),
          ),
        ),
      ],
    );
  }
}

/// [ConsoleStatusText] on its own ground, at the end of a row.
class ConsoleStatus extends StatelessWidget {
  const ConsoleStatus(this.status, {super.key});
  final String status;

  @override
  Widget build(BuildContext context) => Container(
    padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(8, 3, 10, 3)),
    decoration: ShapeDecoration(
      color: statusColor(context, statusTone(status)).withValues(alpha: .15),
      shape: context.style.shapeOf(context.corners(999)),
    ),
    child: ConsoleStatusText(status),
  );
}
