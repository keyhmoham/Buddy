import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../../assistant/presentation/assistant_common.dart';
import '../data/admin_reads.dart';
import 'admin_trust_parts.dart';

class DirectoryAdmin extends AdminSettingsForm {
  const DirectoryAdmin({super.key});
  @override
  ConsumerState<DirectoryAdmin> createState() => _DirectoryAdminState();
}

class _DirectoryAdminState extends AdminSettingsFormState<DirectoryAdmin> {
  final adminGroups = TextEditingController();
  final trustDomain = TextEditingController();
  final bundleUrl = TextEditingController();
  final audience = TextEditingController();
  bool spiffeRequired = false;

  @override
  FutureProvider<Map<String, dynamic>> get read => adminDirectoryProvider;

  @override
  void fill(Map<String, dynamic> data) {
    final st = asJsonMap(data['settings']);
    adminGroups.text = jsonStrings(st['scim_admin_groups']).join(', ');
    trustDomain.text = '${st['spiffe_trust_domain'] ?? ''}';
    bundleUrl.text = '${st['spiffe_bundle_url'] ?? ''}';
    audience.text = '${st['spiffe_audience'] ?? ''}';
    spiffeRequired = st['spiffe_required'] == true;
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
    await showNote(
      context,
      title: context.l10n.scimToken,
      children: [
        CopyBox('${out['base_url']}', label: context.l10n.baseUrl),
        CopyBox('${out['token']}', label: context.l10n.bearerTokenShownOnceTheOld),
      ],
    );
  }

  Future<void> _org([Map<String, dynamic> o = const {}]) async {
    final typed = await askTexts(
      context,
      title: o.isEmpty ? context.l10n.addOrganization : context.l10n.editOrganization,
      fields: [
        AskField(context.l10n.organizationName, initial: '${o['name'] ?? ''}'),
        AskField(
          context.l10n.emailDomains,
          help: context.l10n.commaSeparated,
          initial: jsonStrings(o['domains']).join(', '),
          optional: true,
          code: true,
        ),
      ],
    );
    if (typed == null || !mounted) return;
    await call('enterprise', 'organization_save', {
      if (o['id'] != null) 'id': o['id'],
      'name': typed.first,
      'domains': adminList(typed.last),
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
        ConsoleSection(
          title: context.l10n.directoryScim20,
          subtitle: context.l10n.yourIdentityProviderCreatesUpdatesAnd,
          trailing: OutlinedButton.icon(
            onPressed: _newToken,
            icon: Icon(AppIcons.keyRound, size: context.iconSize(18)),
            label: ConsoleText(context.l10n.newToken),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              copyable(context, context.l10n.baseUrl, '${d['scim_base_url'] ?? ''}'),
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 12)),
                child: ConsoleStatus(d['scim_configured'] == true ? 'active' : context.l10n.needsSetup),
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
        ConsoleList(
          title: context.l10n.organizations,
          subtitle: context.l10n.peopleArePlacedInTheirOrganization,
          trailing: TextButton.icon(
            onPressed: _org,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: ConsoleText(context.l10n.add2),
          ),
          rows: [
            for (final o in orgs)
              ConsoleRow(
                leading: AppAvatar('${o['name'] ?? 'Org'}', size: 36, icon: AppIcons.building2),
                title: '${o['name']}',
                subtitle: jsonStrings(o['domains']).join(', '),
                actions: [
                  RowAction(
                    context.l10n.remove,
                    AppIcons.trash2,
                    () => call('enterprise', 'organization_delete', {'id': o['id']}, 'Removed'),
                    danger: true,
                  ),
                ],
                onTap: () => _org(o),
              ),
          ],
          empty: context.l10n.noOrganizations,
          emptyText: context.l10n.addOneSoPeopleLandIn,
          emptyIcon: AppIcons.building2,
        ),
        SizedBox(height: context.space(16)),
        ConsoleSection(
          title: context.l10n.workloadIdentitySpiffe,
          subtitle: context.l10n.theAgentRuntimeProvesWhoIt,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              adminField(trustDomain, context.l10n.trustDomain, help: context.l10n.eGTootiInternal),
              adminField(bundleUrl, context.l10n.jwksBundleUrl, help: context.l10n.eGHttpSpireOidc8008),
              adminField(audience, context.l10n.audience),
              AppSwitchCard(
                icon: AppIcons.badgeCheck,
                title: context.l10n.requireIt,
                subtitle: spiffeRequired ? context.l10n.callsWithoutAValidSvidAre : context.l10n.optionalForNow,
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
                  label: ConsoleText(context.l10n.saveDirectorySettings),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: context.space(16)),
        ConsoleList(
          title: context.l10n.peopleFromTheDirectory,
          subtitle: context.l10n.provisionedAccounts(people.length),
          rows: [
            for (final p in people)
              ConsoleRow(
                leading: AppAvatar(
                  '${p['user_name'] ?? p['email'] ?? 'User'}',
                  size: 36,
                  icon: p['active'] == true ? AppIcons.person : AppIcons.userRoundX,
                ),
                title: '${p['user_name']}',
                subtitle: [p['email'], jsonStrings(p['groups']).join(', ')].where((x) => '$x'.isNotEmpty).join(' · '),
                end: p['active'] == true
                    ? TextButton(
                        onPressed: () async {
                          final ok = await askFirst(
                            context,
                            title: context.l10n.offboard("${p['user_name']}"),
                            text: context.l10n.disablesTheAccountNowEndsIts,
                            action: context.l10n.offboard2,
                            danger: true,
                          );
                          if (ok) {
                            await call('enterprise', 'deprovision', {'account': p['id']}, 'Offboarded');
                          }
                        },
                        child: ConsoleText(context.l10n.offboard2),
                      )
                    : const ConsoleStatus('disabled'),
              ),
          ],
          empty: context.l10n.noDirectoryPeopleYet,
          emptyText: context.l10n.accountsAppearHereOnceYourIdentity,
          emptyIcon: AppIcons.userRoundX,
        ),
      ],
    );
  }
}
