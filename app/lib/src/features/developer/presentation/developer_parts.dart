import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import '../data/developer_reads.dart';

/// A page of the console: made of one read, shown once that is there.
abstract class DeveloperPage extends ConsumerStatefulWidget {
  const DeveloperPage({super.key, this.org = 'personal'});
  final String org;
}

abstract class DeveloperPageState<T extends DeveloperPage> extends ConsumerState<T> {
  DeveloperRead get read;

  Widget content(BuildContext context);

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
    if (!shown.hasValue) {
      if (shown.isLoading) return const SkeletonList();
      return Center(
        child: Padding(
          padding: context.insets(const EdgeInsets.all(24)),
          child: Text('${shown.error}', textAlign: TextAlign.center),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 1040), child: content(context)),
      ),
    );
  }
}

class DeveloperCard extends StatelessWidget {
  const DeveloperCard({super.key, required this.title, required this.child, this.trailing, this.icon});
  final String title;
  final Widget child;
  final Widget? trailing;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.md)),
      child: SoftCard(
        padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                if (icon != null) ...[
                  SkyIconBadge(icon: icon!, size: 34),
                  SizedBox(width: context.space(AppSpacing.sm)),
                ],
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(
                      context,
                    ).textTheme.titleMedium?.copyWith(fontWeight: context.weight(700), letterSpacing: -.2),
                  ),
                ),
                ?trailing,
              ],
            ),
            SizedBox(height: context.space(AppSpacing.sm)),
            child,
          ],
        ),
      ),
    );
  }
}

class Figure extends StatelessWidget {
  const Figure(this.label, this.value, {super.key, this.hint = ''});
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 200,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: context.text.small,
              fontWeight: context.weight(600),
              color: scheme.onSurfaceVariant,
            ),
          ),
          Text(
            value,
            style: Theme.of(
              context,
            ).textTheme.headlineSmall?.copyWith(fontWeight: context.weight(700), letterSpacing: -.4),
          ),
          if (hint.isNotEmpty)
            Text(
              hint,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
            ),
        ],
      ),
    );
  }
}

Widget empty(BuildContext context, String text) => Padding(
  padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.sm)),
  child: Text(text, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant, height: 1.35)),
);
