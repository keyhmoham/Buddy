import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../../assistant/presentation/assistant_common.dart';
import '../data/admin_reads.dart';
import 'admin_trust_parts.dart';

class SsoAdmin extends AdminSettingsForm {
  const SsoAdmin({super.key});
  @override
  ConsumerState<SsoAdmin> createState() => _SsoAdminState();
}

class _SsoAdminState extends AdminSettingsFormState<SsoAdmin> {
  @override
  FutureProvider<Map<String, dynamic>> get read =>
      adminReadProvider((namespace: 'enterprise', action: 'providers_list'));

  Future<void> _edit([Map<String, dynamic> p = const {}]) async {
    final body = await showAppForm<Map<String, dynamic>>(context, _ProviderForm(p));
    if (body != null) await call('enterprise', 'provider_save', body, 'Saved');
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final providers = jsonList(d['providers']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsoleSection(
          title: context.l10n.singleSignOn,
          subtitle: context.l10n.openidConnectProvidersOktaEntraId,
          trailing: FilledButton.tonalIcon(
            onPressed: _edit,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: ConsoleText(context.l10n.add2),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copyable(context, context.l10n.redirectUriRegisterItWithThe, '${d['redirect_uri'] ?? ''}'),
              if (providers.isEmpty)
                ConsoleEmpty(
                  context.l10n.noProvidersYet,
                  context.l10n.addAnOpenidConnectProviderSo,
                  icon: AppIcons.shieldCheck,
                )
              else
                for (final p in providers)
                  ConsoleRow(
                    leading: AppAvatar(
                      '${p['name'] ?? p['slug'] ?? 'SSO'}',
                      size: 36,
                      icon: p['enabled'] == true ? AppIcons.shieldCheck : AppIcons.circlePause,
                    ),
                    title: '${p['name']} (${p['slug']})',
                    subtitle: [
                      jsonStrings(p['domains']).join(', '),
                      if (p['required'] == true) 'required',
                      '${p['issuer']}',
                    ].where((x) => x.isNotEmpty).join(' · '),
                    status: p['enabled'] == true ? 'active' : 'disabled',
                    actions: [
                      RowAction(
                        context.l10n.remove,
                        AppIcons.trash2,
                        () => call('enterprise', 'provider_delete', {'slug': p['slug']}, 'Removed'),
                        danger: true,
                      ),
                    ],
                    onTap: () => _edit(p),
                  ),
            ],
          ),
        ),
      ],
    );
  }
}

class _ProviderForm extends StatefulWidget {
  const _ProviderForm(this.p);
  final Map<String, dynamic> p;
  @override
  State<_ProviderForm> createState() => _ProviderFormState();
}

class _ProviderFormState extends State<_ProviderForm> {
  late final slug = TextEditingController(text: '${widget.p['slug'] ?? ''}');
  late final name = TextEditingController(text: '${widget.p['name'] ?? ''}');
  late final issuer = TextEditingController(text: '${widget.p['issuer'] ?? ''}');
  late final clientId = TextEditingController(text: '${widget.p['client_id'] ?? ''}');
  final secret = TextEditingController();
  late final domains = TextEditingController(text: jsonStrings(widget.p['domains']).join(', '));
  late final groupsClaim = TextEditingController(text: '${widget.p['groups_claim'] ?? 'groups'}');
  late final adminGroups = TextEditingController(text: jsonStrings(widget.p['admin_groups']).join(', '));
  late bool required = widget.p['required'] == true;
  late bool enabled = widget.p['enabled'] != false;

  @override
  void dispose() {
    for (final c in [slug, name, issuer, clientId, secret, domains, groupsClaim, adminGroups]) {
      c.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: widget.p.isEmpty ? context.l10n.addAProvider : context.l10n.edit2("${widget.p['name']}"),
    submit: context.l10n.save,
    onSubmit: () => Navigator.pop(context, {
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
    children: [
      AppTextField(controller: name, label: context.l10n.nameShownOnTheSignIn),
      AppTextField(controller: slug, label: context.l10n.slug, help: context.l10n.shortIdEGOkta, code: true),
      AppTextField(
        controller: issuer,
        label: context.l10n.issuerUrl,
        help: context.l10n.eGHttpsAcmeOktaCom,
        code: true,
      ),
      AppTextField(controller: clientId, label: context.l10n.clientId2, code: true),
      AppTextField(
        controller: secret,
        label: context.l10n.clientSecret,
        obscure: true,
        help: widget.p.isEmpty ? '' : context.l10n.leaveEmptyToKeepIt,
      ),
      AppTextField(
        controller: domains,
        label: context.l10n.emailDomains,
        help: context.l10n.commaSeparated,
        code: true,
      ),
      AppTextField(controller: groupsClaim, label: context.l10n.groupsClaim, code: true),
      AppTextField(
        controller: adminGroups,
        label: context.l10n.administratorGroups,
        help: context.l10n.membersBecomeAdministrators,
        code: true,
      ),
      ListCard(
        children: [
          QuietSwitchTile(
            icon: AppIcons.lock,
            label: context.l10n.requiredForTheseDomains,
            subtitle: context.l10n.peopleOnTheseDomainsCanOnly,
            value: required,
            onChanged: (v) => setState(() => required = v),
          ),
          QuietSwitchTile(
            icon: AppIcons.power,
            label: context.l10n.onLabel,
            subtitle: context.l10n.offerThisProviderOnTheSign,
            value: enabled,
            onChanged: (v) => setState(() => enabled = v),
          ),
        ],
      ),
    ],
  );
}
