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

class DirectoryAdmin extends AdminSettingsForm {
  const DirectoryAdmin({super.key});
  @override
  State<DirectoryAdmin> createState() => _DirectoryAdminState();
}

class _DirectoryAdminState extends AdminSettingsFormState<DirectoryAdmin> {
  final adminGroups = TextEditingController();
  final trustDomain = TextEditingController();
  final bundleUrl = TextEditingController();
  final audience = TextEditingController();
  bool spiffeRequired = false;

  @override
  Future<Map<String, dynamic>> fetch() async {
    final service = context.read(buddyServiceProvider);
    final results = await Future.wait([
      service.invokeAction('enterprise', 'settings_get'),
      service.invokeAction('enterprise', 'organizations_list'),
      service.invokeAction('enterprise', 'directory_list'),
    ]);
    final settings = asJsonMap(results[0]);
    final st = asJsonMap(settings['settings']);
    adminGroups.text = jsonStrings(st['scim_admin_groups']).join(', ');
    trustDomain.text = '${st['spiffe_trust_domain'] ?? ''}';
    bundleUrl.text = '${st['spiffe_bundle_url'] ?? ''}';
    audience.text = '${st['spiffe_audience'] ?? ''}';
    spiffeRequired = st['spiffe_required'] == true;
    return {
      ...settings,
      'organizations': asJsonMap(results[1])['organizations'],
      'people': asJsonMap(results[2])['people'],
    };
  }

  @override
  void dispose() {
    for (final c in [adminGroups, trustDomain, bundleUrl, audience]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _newToken() async {
    final out = await call('enterprise', 'scim_token_new', const {});
    if (out == null || !mounted) return;
    await showAppDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: AdminText(context.l10n.scimToken),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            copyable(context, context.l10n.baseUrl, '${out['base_url']}'),
            copyable(
              context,
              context.l10n.bearerTokenShownOnceTheOld,
              '${out['token']}',
            ),
          ],
        ),
        actions: [
          FilledButton(
            onPressed: () => Navigator.pop(context),
            child: AdminText(context.l10n.done),
          ),
        ],
      ),
    );
  }

  Future<void> _org([Map<String, dynamic> o = const {}]) async {
    final name = await askText(
      context,
      context.l10n.organizationName,
      initial: '${o['name'] ?? ''}',
    );
    if (name == null || name.trim().isEmpty || !mounted) return;
    final domains = await askText(
      context,
      context.l10n.emailDomainsCommaSeparated,
      initial: jsonStrings(o['domains']).join(', '),
    );
    if (domains == null || !mounted) return;
    await call('enterprise', 'organization_save', {
      if (o['id'] != null) 'id': o['id'],
      'name': name.trim(),
      'domains': adminList(domains),
      if (o['space_id'] != null) 'space_id': o['space_id'],
    }, 'Saved');
  }

  @override
  Widget body(Map<String, dynamic> d) {
    final people = jsonList(d['people']);
    final orgs = jsonList(d['organizations']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSectionCard(
          title: context.l10n.directoryScim20,
          icon: AppIcons.arrowLeftRight,
          subtitle:
              context.l10n.yourIdentityProviderCreatesUpdatesAnd,
          trailing: OutlinedButton.icon(
            onPressed: _newToken,
            icon: Icon(AppIcons.keyRound, size: context.iconSize(18)),
            label: AdminText(context.l10n.newToken),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copyable(context, context.l10n.baseUrl, '${d['scim_base_url'] ?? ''}'),
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 12)),
                child: AdminStatusPill(
                  d['scim_configured'] == true ? 'active' : context.l10n.needsSetup,
                ),
              ),
              adminField(
                adminGroups,
                context.l10n.administratorGroups,
                help: context.l10n.directoryGroupsWhoseMembersAreAdministrators,
              ),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        AdminSectionCard(
          title: context.l10n.organizations,
          icon: AppIcons.building2,
          subtitle:
              context.l10n.peopleArePlacedInTheirOrganization,
          trailing: TextButton.icon(
            onPressed: _org,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: AdminText(context.l10n.add2),
          ),
          child: orgs.isEmpty
              ? AdminEmptyState(
                  context.l10n.noOrganizations,
                  context.l10n.addOneSoPeopleLandIn,
                  icon: AppIcons.building2,
                )
              : Column(
                  children: [
                    for (final o in orgs)
                      ListTile(
                        contentPadding:
                            context.insets(const EdgeInsets.symmetric(vertical: 2)),
                        leading: AppAvatar(
                          '${o['name'] ?? 'Org'}', size: 36,
                          icon: AppIcons.building2),
                        title: AdminText(
                          '${o['name']}',
                          style: TextStyle(fontWeight: context.weight(700)),
                        ),
                        subtitle: AdminText(jsonStrings(o['domains']).join(', ')),
                        onTap: () => _org(o),
                        trailing: IconButton(
                          tooltip: context.l10n.remove,
                          icon: const Icon(AppIcons.trash2),
                          onPressed: () => call(
                            'enterprise',
                            'organization_delete',
                            {'id': o['id']},
                            'Removed',
                          ),
                        ),
                      ),
                  ],
                ),
        ),
        SizedBox(height: context.space(16)),
        AdminSectionCard(
          title: context.l10n.workloadIdentitySpiffe,
          icon: AppIcons.fingerprintPattern,
          subtitle:
              context.l10n.theAgentRuntimeProvesWhoIt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              adminField(trustDomain, context.l10n.trustDomain, help: context.l10n.eGBuddyInternal),
              adminField(
                bundleUrl,
                context.l10n.jwksBundleUrl,
                help: context.l10n.eGHttpSpireOidc8008,
              ),
              adminField(audience, context.l10n.audience),
              AppSwitchCard(
                icon: AppIcons.badgeCheck,
                title: context.l10n.requireIt,
                subtitle: spiffeRequired
                    ? context.l10n.callsWithoutAValidSvidAre
                    : context.l10n.optionalForNow,
                value: spiffeRequired,
                onChanged: (v) => setState(() => spiffeRequired = v),
              ),
              SizedBox(height: context.space(14)),
              Align(
                alignment: AlignmentDirectional.centerStart,
                child: FilledButton.icon(
                  onPressed: () => call('enterprise', 'settings_set', {
                    'scim_admin_groups': adminList(adminGroups.text),
                    'spiffe_trust_domain': trustDomain.text.trim(),
                    'spiffe_bundle_url': bundleUrl.text.trim(),
                    'spiffe_audience': audience.text.trim(),
                    'spiffe_required': spiffeRequired,
                  }, 'Saved'),
                  icon: Icon(AppIcons.save, size: context.iconSize(18)),
                  label: AdminText(context.l10n.saveDirectorySettings),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        AdminSectionCard(
          title: context.l10n.peopleFromTheDirectory,
          icon: AppIcons.people,
          subtitle: context.l10n.provisionedAccounts(people.length),
          child: people.isEmpty
              ? AdminEmptyState(
                  context.l10n.noDirectoryPeopleYet,
                  context.l10n.accountsAppearHereOnceYourIdentity,
                  icon: AppIcons.userRoundX,
                )
              : Column(
                  children: [
                    for (final p in people)
                      ListTile(
                        contentPadding:
                            context.insets(const EdgeInsets.symmetric(vertical: 2)),
                        leading: AppAvatar(
                          '${p['user_name'] ?? p['email'] ?? 'User'}', size: 36,
                          icon: p['active'] == true
                              ? AppIcons.person
                              : AppIcons.userRoundX),
                        title: AdminText(
                          '${p['user_name']}',
                          style: TextStyle(fontWeight: context.weight(700)),
                        ),
                        subtitle: AdminText(
                          [
                            p['email'],
                            jsonStrings(p['groups']).join(', '),
                          ].where((x) => '$x'.isNotEmpty).join(' · '),
                        ),
                        trailing: p['active'] == true
                            ? TextButton(
                                onPressed: () async {
                                  final ok = await showAppDialog<bool>(
                                    context: context,
                                    builder: (context) => AlertDialog(
                                      title:
                                          AdminText(context.l10n.offboard("${p['user_name']}")),
                                      content: AdminText(
                                        context.l10n.disablesTheAccountNowEndsIts,
                                      ),
                                      actions: [
                                        TextButton(
                                          onPressed: () =>
                                              Navigator.pop(context, false),
                                          child: AdminText(context.l10n.cancel),
                                        ),
                                        FilledButton(
                                          onPressed: () =>
                                              Navigator.pop(context, true),
                                          child: AdminText(context.l10n.offboard2),
                                        ),
                                      ],
                                    ),
                                  );
                                  if (ok == true) {
                                    await call('enterprise', 'deprovision', {
                                      'account': p['id'],
                                    }, 'Offboarded');
                                  }
                                },
                                child: AdminText(context.l10n.offboard2),
                              )
                            : const AdminStatusPill('disabled'),
                      ),
                  ],
                ),
        ),
      ],
    );
  }
}
