import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_tone.dart';
import '../data/developer_reads.dart';

/// A page of the console: made of one read, shown once that is there.
abstract class DeveloperPage extends ConsumerStatefulWidget {
  const DeveloperPage({super.key, this.org = 'personal'});
  final String org;
}

abstract class DeveloperPageState<T extends DeveloperPage> extends ConsumerState<T> {
  DeveloperRead get read;

  /// The parts of the page, from its top.
  List<Widget> parts(BuildContext context);

  Json get data => ref.read(read).value ?? const {};

  Future<Json> call(String action, [Json body = const {}]) =>
      ref.read(buddyServiceProvider).developer(action, {'org': widget.org, ...body});

  Future<void> reload() async {
    ref.invalidate(read);
    try {
      await ref.read(read.future);
    } catch (e) {
      // With nothing to show, the page itself says it.
      if (mounted && ref.read(read).hasValue) say(errorText(e));
    }
  }

  /// Runs a change, reports its error, and reloads.
  Future<void> change(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      say(errorText(e));
    }
    if (mounted) await reload();
  }

  @override
  Widget build(BuildContext context) {
    final shown = ref.watch(read);
    if (!shown.hasValue && shown.isLoading) return const SkeletonPage();
    final gutter = context.space(MediaQuery.sizeOf(context).width < Breakpoints.compact ? 16 : 32);
    return RefreshIndicator(
      onRefresh: reload,
      child: ListView(
        padding: EdgeInsets.fromLTRB(gutter, context.space(8), gutter, context.space(48)),
        children: !shown.hasValue
            ? [SettingsError(errorText(shown.error!), onRetry: reload)]
            : [
                for (final (i, part) in parts(context).indexed) ...[
                  if (i > 0) SizedBox(height: context.space(24)),
                  Align(
                    alignment: AlignmentDirectional.topCenter,
                    child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1040), child: part),
                  ),
                ],
              ],
      ),
    );
  }
}

/// Parts of a page that belong together: a search and what it found.
class DeveloperStack extends StatelessWidget {
  const DeveloperStack(this.children, {super.key});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: context.space(12), children: children);
}

/// A row that explains something, as long as that takes.
class DeveloperNote extends StatelessWidget {
  const DeveloperNote({super.key, this.icon = AppIcons.info, required this.title, required this.text, this.end});
  final IconData icon;
  final String title, text;
  final Widget? end;

  @override
  Widget build(BuildContext context) => AppRow(
    leading: IconTile(icon),
    title: title,
    titleLines: 3,
    subtitle: text.isEmpty ? null : Text(text, style: AppRow.subtitleStyle(context)),
    end: end,
  );
}

/// One line of what a check found.
class DeveloperIssue extends StatelessWidget {
  const DeveloperIssue(this.text, {super.key, this.good = false, this.failed = false});
  final String text;
  final bool good, failed;

  @override
  Widget build(BuildContext context) {
    final tone = good
        ? StatusTone.ok
        : failed
        ? StatusTone.bad
        : StatusTone.warn;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(statusIcon(tone), size: context.iconSize(18), color: statusColor(context, tone)),
        SizedBox(width: context.space(8)),
        Expanded(
          child: SelectableText(
            text,
            style: TextStyle(fontSize: context.text.label, height: 1.4, color: context.palette.ink),
          ),
        ),
      ],
    );
  }
}
