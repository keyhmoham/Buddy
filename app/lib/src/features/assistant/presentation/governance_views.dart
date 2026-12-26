import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/widgets/avatar_face.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/app_dependencies.dart';
import 'assistant_common.dart';

/// A project's saved credentials, shown in its settings: names and lengths,
/// never values.

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.child,
    this.subtitle,
    this.icon,
    this.trailing,
  });
  final String title;
  final String? subtitle;
  final IconData? icon;
  final Widget? trailing;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return AppCard(
      child: Padding(
        padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(18, 16, 14, 16)),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (icon != null) ...[
                  Icon(icon, size: context.iconSize(20), color: scheme.primary),
                  SizedBox(width: context.space(10)),
                ],
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: context.text.lead,
                          fontWeight: context.weight(700),
                          letterSpacing: -.1,
                        ),
                      ),
                      if (subtitle != null) ...[
                        SizedBox(height: context.space(3)),
                        Text(
                          subtitle!,
                          style: TextStyle(
                            fontSize: context.text.small,
                            height: 1.3,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                if (trailing != null) trailing!,
              ],
            ),
            SizedBox(height: context.space(14)),
            child,
          ],
        ),
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  const _Empty(this.title, this.body, {this.icon});
  final String title;
  final String body;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 20, horizontal: 8)),
      child: Column(
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: ShapeDecoration(
              color: ThemeRoles.wellFill(context),
              shape: context.style.shape(context.corner(20)),
            ),
            child: Icon(
              icon ?? AppIcons.inbox,
              color: ThemeRoles.wellInk(context),
            ),
          ),
          SizedBox(height: context.space(12)),
          Text(title, style: TextStyle(fontWeight: context.weight(700))),
          SizedBox(height: context.space(4)),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

/// A project's saved credentials: names and lengths, never values. Agents use
/// them as {{secret:name}} and the node fills them in.
class SecretsView extends StatefulWidget {
  const SecretsView({
    super.key,
    required this.dependencies,
    required this.space,
  });
  final AppDependencies dependencies;
  final String space;

  @override
  State<SecretsView> createState() => _SecretsViewState();
}

class _SecretsViewState extends State<SecretsView> {
  List<Map<String, dynamic>> secrets = const [];
  bool loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final out = await runAction(
      context,
      widget.dependencies,
      'governance',
      'secret_list',
      {'space': widget.space},
    );
    if (!mounted) return;
    setState(() {
      if (out != null) secrets = jsonList(out['secrets']);
      loading = false;
    });
  }

  Future<void> _add() async {
    final name = await askText(context, context.l10n.name, hint: context.l10n.eGStripeKey);
    if (name == null || name.trim().isEmpty || !mounted) return;
    final value = await askText(context, context.l10n.valueOf(name), obscure: true);
    if (value == null || value.isEmpty || !mounted) return;
    final out = await runAction(
      context,
      widget.dependencies,
      'governance',
      'secret_set',
      {'space': widget.space, 'name': name.trim(), 'value': value},
      'Saved to the vault',
    );
    if (out != null) await _load();
  }

  @override
  Widget build(BuildContext context) {
    if (loading) return const SkeletonList(itemCount: 3);
    return _Section(
      title: context.l10n.savedCredentials,
      icon: AppIcons.keyRound,
      subtitle:
          context.l10n.namesAndLengthsOnlyNeverValues,
      trailing: TextButton.icon(
        onPressed: _add,
        icon: Icon(AppIcons.plus, size: context.iconSize(18)),
        label: Text(context.l10n.add2),
      ),
      child: secrets.isEmpty
          ? _Empty(
              context.l10n.noSavedCredentials,
              context.l10n.agentsAskForOneWithA,
              icon: AppIcons.keyRound,
            )
          : Column(
              children: [
                for (final s in secrets)
                  ListTile(
                    contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 2)),
                    leading: Builder(builder: (context) {
                      const size = 40.0;
                      final corners = context.avatarBorderRadius(size);
                      return AvatarFace(
                        size: size,
                        borderRadius: corners,
                        backgroundColor: ThemeRoles.wellFill(context),
                        child: Icon(
                          AppIcons.keyRound,
                          color: ThemeRoles.wellInk(context),
                        ),
                      );
                    }),
                    title: Text(
                      '${s['name']}',
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    subtitle: Text(
                      [
                        '•' *
                            ((s['length'] as num?)?.toInt().clamp(4, 12) ?? 8),
                        if ('${s['site'] ?? ''}'.isNotEmpty) '${s['site']}',
                        context.l10n.useAsSecret("${s['name']}"),
                      ].join(' · '),
                    ),
                    trailing: IconButton(
                      tooltip: context.l10n.delete2,
                      icon: const Icon(AppIcons.trash2),
                      onPressed: () async {
                        final out = await runAction(
                          context,
                          widget.dependencies,
                          'governance',
                          'secret_delete',
                          {'id': s['id']},
                          appL10n.data('Deleted'),
                        );
                        if (out != null) await _load();
                      },
                    ),
                  ),
              ],
            ),
    );
  }
}
