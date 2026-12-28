import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../customization/app_style.dart';
import '../theme/style_context.dart';
import '../tokens/app_icons.dart';
import '../tokens/app_shape.dart';
import '../tokens/app_spacing.dart';
import 'app_inputs.dart' show AppChoice;
import 'app_menu.dart';
import 'glass_surface.dart';
import 'page_metrics.dart';
import 'page_parts.dart';
import 'page_tiles.dart';
import 'panel_empty.dart';
import 'quiet_list.dart';
import 'row_parts.dart';
import 'sky_ui.dart';

/// The settings vocabulary: captioned groups of rows, picker rows that open
/// a sheet, key/value rows, empty and error states, and one pull-to-refresh
/// hook. Every settings page and embedded panel is built from these so they
/// read as one system.

/// An account id the way people can read it: `0000…0001`, never the full
/// 32 characters running off the card.
String shortAccountId(String id) => id.length <= 14 ? id : '${id.substring(0, 6)}…${id.substring(id.length - 4)}';

/// The name of a group, with an optional widget at its end.
class SettingsCaption extends StatelessWidget {
  const SettingsCaption(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => trailing == null
      ? SectionTitle(text)
      : Row(
          children: [
            Expanded(child: SectionTitle(text)),
            Padding(padding: context.insets(const EdgeInsets.fromLTRB(4, 16, 4, 6)), child: trailing),
          ],
        );
}

/// A quiet note under a group.
class SettingsFooter extends StatelessWidget {
  const SettingsFooter(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(4, 10, 4, 0)),
    child: Text(text, style: AppRow.subtitleStyle(context)),
  );
}

/// A named card of rows with a line between them.
class SettingsGroup extends StatelessWidget {
  const SettingsGroup({super.key, required this.children, this.caption, this.captionTrailing, this.footer, this.inset});
  final List<Widget> children;
  final String? caption;
  final Widget? captionTrailing;
  final String? footer;

  /// Where the line between two rows begins; by default at their text.
  final double? inset;

  @override
  Widget build(BuildContext context) => children.isEmpty
      ? const SizedBox.shrink()
      : _Captioned(
          caption: caption,
          trailing: captionTrailing,
          footer: footer,
          child: QuietList(inset: inset, children: children),
        );
}

/// A named card around free content (controls, text, chips).
class SettingsCard extends StatelessWidget {
  const SettingsCard({super.key, required this.child, this.caption, this.captionTrailing, this.footer, this.padding});
  final Widget child;
  final String? caption;
  final Widget? captionTrailing;
  final String? footer;
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => _Captioned(
    caption: caption,
    trailing: captionTrailing,
    footer: footer,
    child: GlassSurface(
      borderRadius: context.corners(AppShape.inner),
      child: Padding(padding: padding ?? context.insets(const EdgeInsets.all(16)), child: child),
    ),
  );
}

class _Captioned extends StatelessWidget {
  const _Captioned({required this.child, this.caption, this.trailing, this.footer});
  final Widget child;
  final String? caption, footer;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (caption == null) SizedBox(height: context.space(12)) else SettingsCaption(caption!, trailing: trailing),
      child,
      if (footer != null) SettingsFooter(footer!),
    ],
  );
}

/// A row that shows a fact: its name, and the value at the end.
class SettingsInfoRow extends StatelessWidget {
  const SettingsInfoRow({super.key, required this.label, this.value, this.trailing});
  final String label;
  final String? value;

  /// Replaces [value] with a widget such as a status chip.
  final Widget? trailing;

  @override
  Widget build(BuildContext context) => ConstrainedBox(
    constraints: const BoxConstraints(minHeight: 56),
    child: Padding(
      padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
      child: LayoutBuilder(
        builder: (context, box) => Row(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: box.maxWidth * .65),
              child: Text(label, style: AppRow.titleStyle(context)),
            ),
            SizedBox(width: context.metrics.rowGap),
            Expanded(
              child: trailing != null
                  ? Align(alignment: AlignmentDirectional.centerEnd, child: trailing)
                  : Text(
                      value == null || value!.isEmpty ? '—' : value!,
                      textAlign: TextAlign.end,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: AppRow.subtitleStyle(context),
                    ),
            ),
          ],
        ),
      ),
    ),
  );
}

/// A row showing the current value of a choice; tapping opens a sheet that
/// lists every option. Replaces wrapping chips for pickers.
class SettingsChoiceRow<T> extends StatelessWidget {
  const SettingsChoiceRow({
    super.key,
    required this.icon,
    required this.label,
    required this.choices,
    required this.value,
    required this.onChanged,
    this.hint,
  });
  final IconData icon;
  final String label;
  final String? hint;
  final List<AppChoice<T>> choices;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final current = choices.where((c) => c.value == value).firstOrNull;
    return QuietTile(
      icon: icon,
      label: label,
      onTap: () async {
        final picked = await showSettingsChoice<T>(context, title: label, hint: hint, choices: choices, value: value);
        if (picked != null && picked != value) onChanged(picked);
      },
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 140),
            child: Text(
              current != null ? context.l10n.data(current.label) : '${value ?? ''}',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppRow.subtitleStyle(context),
            ),
          ),
          SizedBox(width: context.space(6)),
          const RowArrow(),
        ],
      ),
    );
  }
}

/// Lists [choices] with the current one checked; resolves to the tapped
/// value, or null when dismissed.
///
/// Phones get a bottom sheet. Wider windows get a floating panel pinned to
/// the row that opened it, never a sheet.
Future<T?> showSettingsChoice<T>(
  BuildContext context, {
  required String title,
  required List<AppChoice<T>> choices,
  required T? value,
  String? hint,
}) => showAppPicker<T>(
  context: context,
  anchor: context,
  maxWidth: 360,
  builder: (context) => SingleChildScrollView(
    child: Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(16, 4, 16, 16)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SheetTitle(title, text: hint ?? ''),
          AppChoiceList<T>(choices: choices, value: value, onChanged: (v) => Navigator.of(context).pop(v)),
        ],
      ),
    ),
  ),
);

/// One of a few things, each on a row of its own with what it means; the one
/// chosen has a tick.
class AppChoiceList<T> extends StatelessWidget {
  const AppChoiceList({super.key, required this.choices, required this.value, required this.onChanged});
  final List<AppChoice<T>> choices;
  final T? value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) => QuietList(
    // Without icons the lines begin where the words do.
    inset: choices.any((c) => c.icon != null) ? null : 12,
    children: [
      for (final c in choices)
        Semantics(
          inMutuallyExclusiveGroup: true,
          selected: c.value == value,
          child: QuietTile(
            icon: c.icon,
            label: c.label,
            subtitle: c.hint,
            trailing: c.value == value
                ? Icon(AppIcons.check, size: context.iconSize(20), color: context.palette.accentText)
                : const SizedBox.shrink(),
            onTap: () => onChanged(c.value),
          ),
        ),
    ],
  );
}

/// Centred icon, title and message for a group with nothing to show.
class SettingsEmpty extends StatelessWidget {
  const SettingsEmpty({super.key, required this.icon, required this.title, this.message});
  final IconData icon;
  final String title;
  final String? message;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
    child: PanelEmpty(icon: icon, title: title, message: message ?? '', compact: true),
  );
}

/// Spinner row shown while a group's data loads.
class SettingsLoading extends StatelessWidget {
  const SettingsLoading({super.key});

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.xl)),
    child: const Center(child: SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.5))),
  );
}

/// A load failure in place, with a retry.
class SettingsError extends StatelessWidget {
  const SettingsError(this.message, {super.key, this.onRetry});
  final String message;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.only(top: 12)),
    child: ListCard(
      children: [
        AppRow(
          minHeight: 56,
          leading: const IconTile(AppIcons.warning, size: 36, warning: true),
          title: context.l10n.couldNotLoad,
          subtitle: Text(message, maxLines: 4, overflow: TextOverflow.ellipsis, style: AppRow.subtitleStyle(context)),
          end: onRetry == null ? null : RowButton(label: context.l10n.retry, onPressed: onRetry),
        ),
      ],
    ),
  );
}

/// A coloured pill for a status such as "Verified" or "This device".
class SettingsPill extends StatelessWidget {
  const SettingsPill(this.label, {super.key, this.color, this.icon});
  final String label;
  final Color? color;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => SoftMetaChip(label: label, icon: icon, accent: color);
}

// ---------------------------------------------------------------- refresh

/// Lets embedded panels hook into the settings page's pull-to-refresh (and
/// the refresh button on wide layouts) without owning a scroll view.
class SettingsRefreshRegistry {
  final _callbacks = <Future<void> Function()>[];

  void add(Future<void> Function() callback) => _callbacks.add(callback);
  void remove(Future<void> Function() callback) => _callbacks.remove(callback);

  /// Reloads every registered panel.
  Future<void> refreshAll() => Future.wait([for (final c in List.of(_callbacks)) c()]);

  bool get isEmpty => _callbacks.isEmpty;
}

class SettingsRefreshScope extends InheritedWidget {
  const SettingsRefreshScope({super.key, required this.registry, required super.child});
  final SettingsRefreshRegistry registry;

  static SettingsRefreshRegistry? maybeOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<SettingsRefreshScope>()?.registry;

  @override
  bool updateShouldNotify(SettingsRefreshScope old) => registry != old.registry;
}

/// Registers [onRefresh] with the surrounding [SettingsRefreshScope] for as
/// long as it is mounted. Outside settings it does nothing.
class SettingsRefreshHook extends StatefulWidget {
  const SettingsRefreshHook({super.key, required this.onRefresh, required this.child});
  final Future<void> Function() onRefresh;
  final Widget child;

  @override
  State<SettingsRefreshHook> createState() => _SettingsRefreshHookState();
}

class _SettingsRefreshHookState extends State<SettingsRefreshHook> {
  SettingsRefreshRegistry? _registry;
  late Future<void> Function() _callback;

  Future<void> _run() => _callback();

  @override
  void initState() {
    super.initState();
    _callback = widget.onRefresh;
    _registry = SettingsRefreshScope.maybeOf(context)?..add(_run);
  }

  @override
  void didUpdateWidget(SettingsRefreshHook old) {
    super.didUpdateWidget(old);
    _callback = widget.onRefresh;
  }

  @override
  void dispose() {
    _registry?.remove(_run);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
