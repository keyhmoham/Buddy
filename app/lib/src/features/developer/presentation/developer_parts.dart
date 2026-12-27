import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/live/live_event.dart';
import '../../../core/live/live_reader.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import 'developer_format.dart';

void snack(BuildContext context, String text) =>
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));

Future<String?> ask(BuildContext context, String title, String label,
    {String hint = '', String action = 'Save', String initial = ''}) async {
  final controller = TextEditingController(text: initial);
  final value = await showAppDialog<String>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
              labelText: label,
              hintText: hint,
              border: const OutlineInputBorder()),
          onSubmitted: (v) => Navigator.pop(context, v)),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.l10n.data(action))),
      ],
    ),
  );
  controller.dispose();
  return value;
}

Future<bool> confirm(BuildContext context, String title, String body,
    {String action = 'Continue'}) async {
  final ok = await showAppDialog<bool>(
    context: context,
    builder: (context) => AlertDialog(
      title: Text(title),
      content: Text(body),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel)),
        FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.data(action))),
      ],
    ),
  );
  return ok == true;
}

/// Loads one view of the console and shows it once it is there.
abstract class Loaded extends ConsumerStatefulWidget {
  const Loaded({super.key, this.org = 'personal'});
  final String org;
}

abstract class LoadedState<T extends Loaded> extends ConsumerState<T> {
  Json data = const {};
  bool loading = true;
  String? error;

  Future<Json> fetch();

  /// What changes this view while it is on screen.
  LiveInterest? get follows => null;
  LiveReader? _reader;

  Widget content(BuildContext context);

  Future<Json> call(String action, [Json body = const {}]) =>
      ref.read(buddyServiceProvider).developer(action, {'org': widget.org, ...body});

  @override
  void initState() {
    super.initState();
    if (follows case final interest?) {
      _reader = LiveReader(ref.read(liveProvider), interest, reload, unheard: const Duration(seconds: 5));
    }
    reload();
  }

  @override
  void dispose() {
    _reader?.close();
    super.dispose();
  }

  Future<void> reload() async {
    try {
      final d = await fetch();
      if (!mounted) return;
      setState(() {
        data = d;
        loading = false;
        error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          loading = false;
          error = '$e';
        });
      }
    }
  }

  /// Runs a change, reports its error, and reloads.
  Future<void> change(Future<void> Function() fn) async {
    try {
      await fn();
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
    await reload();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const SkeletonList();
    if (error != null) {
      return Center(
          child: Padding(
              padding: context.insets(const EdgeInsets.all(24)),
              child: Text(error!, textAlign: TextAlign.center)));
    }
    return RefreshIndicator(
      onRefresh: reload,
      child: Align(
        alignment: Alignment.topCenter,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1040),
          child: content(context),
        ),
      ),
    );
  }
}

class DeveloperCard extends StatelessWidget {
  const DeveloperCard({required this.title, required this.child, this.trailing, this.icon});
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
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            if (icon != null) ...[
              SkyIconBadge(icon: icon!, size: 34),
              SizedBox(width: context.space(AppSpacing.sm)),
            ],
            Expanded(
                child: Text(title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: context.weight(700), letterSpacing: -.2))),
            if (trailing != null) trailing!,
          ]),
          SizedBox(height: context.space(AppSpacing.sm)),
          child,
        ]),
      ),
    );
  }
}

class Figure extends StatelessWidget {
  const Figure(this.label, this.value, {this.hint = ''});
  final String label;
  final String value;
  final String hint;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 200,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label,
            style: TextStyle(
                fontSize: context.text.small,
                fontWeight: context.weight(600),
                color: scheme.onSurfaceVariant)),
        Text(value,
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: context.weight(700), letterSpacing: -.4)),
        if (hint.isNotEmpty)
          Text(hint,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant)),
      ]),
    );
  }
}

Widget empty(BuildContext context, String text) => Padding(
    padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.sm)),
    child: Text(text,
        style: TextStyle(
            color: Theme.of(context).colorScheme.onSurfaceVariant,
            height: 1.35)));
