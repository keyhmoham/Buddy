import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../shared/widgets/avatar.dart';
import '../../assistant/presentation/assistant_common.dart';
import 'admin_cards.dart';
import 'admin_trust_parts.dart';
import 'admin_widgets.dart';

class SsoAdmin extends AdminSettingsForm {
  const SsoAdmin({super.key});
  @override
  State<SsoAdmin> createState() => _SsoAdminState();
}

class _SsoAdminState extends AdminSettingsFormState<SsoAdmin> {
  @override
  Future<Map<String, dynamic>> fetch() async => asJsonMap(
        await context.read(buddyServiceProvider).invokeAction('enterprise', 'providers_list'),
      );

  Future<void> _edit([Map<String, dynamic> p = const {}]) async {
    final body = await showAppDialog<Map<String, dynamic>>(
      context: context,
      builder: (_) => _ProviderDialog(p),
    );
    if (body != null) await call('enterprise', 'provider_save', body, 'Saved');
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final providers = jsonList(d['providers']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: context.l10n.singleSignOn,
          icon: AppIcons.shieldCheck,
          subtitle:
              context.l10n.openidConnectProvidersOktaEntraId,
          trailing: FilledButton.tonalIcon(
            onPressed: _edit,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: AdminText(context.l10n.add2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copyable(
                context,
                context.l10n.redirectUriRegisterItWithThe,
                '${d['redirect_uri'] ?? ''}',
              ),
              if (providers.isEmpty)
                AdminEmptyState(
                  context.l10n.noProvidersYet,
                  context.l10n.addAnOpenidConnectProviderSo,
                  icon: AppIcons.shieldCheck,
                )
              else
                for (final p in providers)
                  ListTile(
                    contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
                    leading: AppAvatar(
                      '${p['name'] ?? p['slug'] ?? 'SSO'}', size: 36,
                      icon: p['enabled'] == true
                          ? AppIcons.shieldCheck
                          : AppIcons.circlePause),
                    title: AdminText(
                      '${p['name']} (${p['slug']})',
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    subtitle: AdminText(
                      [
                        jsonStrings(p['domains']).join(', '),
                        if (p['required'] == true) 'required',
                        '${p['issuer']}',
                      ].where((x) => x.isNotEmpty).join(' · '),
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AdminStatusPill(
                          p['enabled'] == true ? 'active' : 'disabled',
                        ),
                        IconButton(
                          tooltip: context.l10n.remove,
                          icon: const Icon(AppIcons.trash2),
                          onPressed: () => call(
                            'enterprise',
                            'provider_delete',
                            {'slug': p['slug']},
                            'Removed',
                          ),
                        ),
                      ],
                    ),
                    onTap: () => _edit(p),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProviderDialog extends StatefulWidget {
  const _ProviderDialog(this.p);
  final Map<String, dynamic> p;
  @override
  State<_ProviderDialog> createState() => _ProviderDialogState();
}

class _ProviderDialogState extends State<_ProviderDialog> {
  late final slug = TextEditingController(text: '${widget.p['slug'] ?? ''}');
  late final name = TextEditingController(text: '${widget.p['name'] ?? ''}');
  late final issuer = TextEditingController(
    text: '${widget.p['issuer'] ?? ''}',
  );
  late final clientId = TextEditingController(
    text: '${widget.p['client_id'] ?? ''}',
  );
  final secret = TextEditingController();
  late final domains = TextEditingController(
    text: jsonStrings(widget.p['domains']).join(', '),
  );
  late final groupsClaim = TextEditingController(
    text: '${widget.p['groups_claim'] ?? 'groups'}',
  );
  late final adminGroups = TextEditingController(
    text: jsonStrings(widget.p['admin_groups']).join(', '),
  );
  late bool required = widget.p['required'] == true;
  late bool enabled = widget.p['enabled'] != false;

  @override
  void dispose() {
    for (final c in [
      slug,
      name,
      issuer,
      clientId,
      secret,
      domains,
      groupsClaim,
      adminGroups,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: AdminText(
          widget.p.isEmpty ? context.l10n.addAProvider : context.l10n.edit2("${widget.p['name']}"),
        ),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                adminField(slug, context.l10n.slug, help: context.l10n.shortIdEGOkta),
                adminField(name, context.l10n.nameShownOnTheSignIn),
                adminField(issuer, context.l10n.issuerUrl, help: context.l10n.eGHttpsAcmeOktaCom),
                adminField(clientId, context.l10n.clientId2),
                adminField(
                  secret,
                  context.l10n.clientSecret,
                  secret: true,
                  help: widget.p.isEmpty ? null : context.l10n.leaveEmptyToKeepIt,
                ),
                adminField(domains, context.l10n.emailDomains, help: context.l10n.commaSeparated),
                adminField(groupsClaim, context.l10n.groupsClaim),
                adminField(
                  adminGroups,
                  context.l10n.administratorGroups,
                  help: context.l10n.membersBecomeAdministrators,
                ),
                SizedBox(height: context.space(4)),
                AppSwitchCard(
                  title: context.l10n.requiredForTheseDomains,
                  subtitle: context.l10n.peopleOnTheseDomainsCanOnly,
                  value: required,
                  onChanged: (v) => setState(() => required = v),
                ),
                SizedBox(height: context.space(8)),
                AppSwitchCard(
                  title: context.l10n.onLabel,
                  subtitle: context.l10n.offerThisProviderOnTheSign,
                  value: enabled,
                  onChanged: (v) => setState(() => enabled = v),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: AdminText(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, {
              if (widget.p['id'] != null) 'id': widget.p['id'],
              'slug': slug.text.trim(),
              'name': name.text.trim(),
              'issuer': issuer.text.trim(),
              'client_id': clientId.text.trim(),
              if (secret.text.isNotEmpty) 'client_secret': secret.text,
              'domains': adminList(domains.text),
              'groups_claim': groupsClaim.text.trim(),
              'admin_groups': adminList(adminGroups.text),
              'required': required,
              'enabled': enabled,
            }),
            child: AdminText(context.l10n.save),
          ),
        ],
      );
}
