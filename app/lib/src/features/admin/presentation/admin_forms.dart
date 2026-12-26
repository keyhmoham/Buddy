import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../shared/widgets/backend_action_ui.dart';
import 'admin_agent_forms.dart';
import 'admin_mcp_form.dart';
import 'admin_payout_form.dart';
import 'admin_user_forms.dart';

/// Reads backend data a form needs to offer choices (providers, categories).
typedef AdminLookup = Future<dynamic> Function(
    String namespace, String action, Map<String, dynamic> body);

/// Keys in an initial body that only describe the target to the form (its
/// display name, current figures). They are never sent to the backend.
const _contextKeys = {'_name', '_cap', '_spent', '_amount', '_kind', '_cost'};

/// Opens the purpose-built form for an admin action and returns the request
/// body, or null when the operator cancels. Actions without a dedicated form
/// fall back to the generic validated form.
Future<Map<String, dynamic>?> showAdminActionForm(
  BuildContext context, {
  required String namespace,
  required String action,
  Map<String, dynamic> initialBody = const {},
  required AdminLookup lookup,
}) {
  final key = '$namespace.$action';
  final body = initialBody;
  final name = '${body['_name'] ?? ''}';
  Widget? form = switch (key) {
    'users.account_update' => UserForm(initial: body),
    'users.account_password' => PasswordForm(initial: body),
    'users.account_delete' => ConfirmForm(
        initial: body,
        icon: AppIcons.userRoundMinus,
        title: context.l10n.deleteNameQuestion(name.isEmpty ? context.l10n.thisUser : name),
        message:
            context.l10n.theAccountItsSignInAnd,
        submit: context.l10n.deleteUser,
        destructive: true),
    'spaces.space_delete' => ConfirmForm(
        initial: body,
        icon: AppIcons.folderX,
        title: context.l10n.deleteNameQuestion(name.isEmpty ? context.l10n.thisProject : name),
        message:
            context.l10n.itsRoomsFilesMachineAndVolume,
        submit: context.l10n.deleteProject,
        destructive: true),
    'bots.bot_delete' => ConfirmForm(
        initial: body,
        icon: AppIcons.trash2,
        title: context.l10n.deleteNameQuestion(name.isEmpty ? context.l10n.thisAgent : name),
        message:
            context.l10n.projectsUsingItLoseItAnd,
        submit: context.l10n.deleteAgent,
        destructive: true),
    'tools.mcp_delete' => ConfirmForm(
        initial: body,
        icon: AppIcons.trash2,
        title: context.l10n.deleteNameQuestion(name.isEmpty ? context.l10n.thisAppLower : name),
        message:
            context.l10n.projectsThatAddedItCanNo,
        submit: context.l10n.delete2,
        destructive: true),
    'bots.agent_import_samples' => ConfirmForm(
        initial: body,
        icon: AppIcons.download,
        title: context.l10n.importAgencyAgents,
        message:
            context.l10n.addsTheAgencyAgentsCatalogueHundreds,
        submit: context.l10n.importLabel),
    'spaces.computer' => _computerForm(body),
    'finance.wallet_mint' => GrantForm(initial: body),
    'finance.budget_set' => BudgetForm(initial: body),
    'finance.payout_resolve' => PayoutForm(initial: body),
    'bots.bot_create' ||
    'bots.bot_edit' =>
      AgentForm(initial: body, lookup: lookup, editing: action == 'bot_edit'),
    'market.publish' => PublishForm(initial: body, lookup: lookup),
    'market.deny' => DenyForm(initial: body),
    'tools.mcp_register' ||
    'tools.mcp_update' =>
      McpForm(initial: body, editing: action == 'mcp_update'),
    _ => null,
  };
  if (form == null) {
    return showBackendActionForm(context,
        namespace: namespace,
        action: action,
        initialBody: {
          for (final e in body.entries)
            if (!_contextKeys.contains(e.key)) e.key: e.value
        });
  }
  return showAppForm<Map<String, dynamic>>(context, form);
}

/// What to tell the operator after an action succeeds.
String adminActionDone(String namespace, String action) =>
    {
      'users.account_update': appL10n.userUpdated,
      'users.account_password': appL10n.passwordChanged,
      'users.account_delete': appL10n.userDeleted,
      'finance.wallet_mint': appL10n.creditsGranted,
      'finance.budget_set': appL10n.budgetSaved,
      'finance.purchases_label': appL10n.purchasesRelabelled,
      'finance.payout_resolve': appL10n.payoutResolved,
      'spaces.space_delete': appL10n.projectDeleted,
      'spaces.computer': appL10n.computerUpdated,
      'users.admin_chat_report_resolve': appL10n.reportUpdated,
      'talent.admin_request_status': appL10n.requestUpdated,
      'talent.partner_key_create': appL10n.partnerKeyCreated,
      'talent.partner_key_revoke': appL10n.partnerKeyRevoked,
      'spaces.admin_terminate_sandbox': appL10n.machineTerminated,
      'bots.bot_create': appL10n.agentCreated,
      'bots.bot_edit': appL10n.agentSaved,
      'bots.bot_delete': appL10n.agentDeleted,
      'bots.agent_import_samples': appL10n.agencyAgentsImported,
      'tools.mcp_register': appL10n.serverAdded,
      'tools.mcp_update': appL10n.serverSaved,
      'tools.mcp_delete': appL10n.deleted,
      'tools.mcp_oauth_set': appL10n.signInClientSaved,
      'market.publish': appL10n.listedInTheMarket,
      'market.approve': appL10n.listingApproved,
      'market.deny': appL10n.listingDenied,
      'market.unpublish': appL10n.removedFromTheMarket,
      'llm.llm_provider_set': appL10n.modelsSaved,
      'llm.llm_decision_set': appL10n.decisionModelSaved,
      'llm.llm_memory_set': appL10n.memoryModelsSaved,
      'llm.llm_image_set': appL10n.imageModelSaved,
      'llm.llm_voice_set': appL10n.voiceModelSaved,
      'admin.plugins_load': appL10n.moduleLoaded,
      'admin.plugins_unload': appL10n.moduleUnloaded,
      'admin.plugins_stop': appL10n.moduleStopped,
      'admin.plugins_set_active': appL10n.activeAdapterSwitched,
      'settings.update': appL10n.settingsSaved,
    }['$namespace.$action'] ??
    'Done';

Widget _computerForm(Map<String, dynamic> body) {
  final op = '${body['operation'] ?? 'status'}';
  final (icon, title, message, destructive) = switch (op) {
    'provision' => (
        AppIcons.power,
        'Start the computer?',
        'Creates or wakes the project computer. It is billed while awake.',
        false
      ),
    'keepalive' => (
        AppIcons.coffee,
        'Keep the computer awake?',
        'Resets its idle timer so it does not fall asleep soon.',
        false
      ),
    'sleep' => (
        AppIcons.moon,
        'Put the computer to sleep?',
        'Running work in the project stops; files stay on its volume.',
        true
      ),
    'replace' => (
        AppIcons.refreshCw,
        'Replace the computer?',
        'A fresh machine is created from the base image. Anything outside the project volume is lost.',
        true
      ),
    'forget_logins' => (
        AppIcons.userRoundX,
        'Forget the browser\'s logins?',
        'The desktop browser keeps the sites it is signed in to across sleeps and replacements. This signs it out of all of them; nothing else is touched.',
        true
      ),
    _ => (
        AppIcons.info,
        'Check the computer?',
        'Asks the provider for the machine’s current state.',
        false
      ),
  };
  return ConfirmForm(
      initial: body,
      icon: icon,
      title: title,
      message: message,
      submit: op == 'status' ? appL10n.check : appL10n.continueLabel2,
      destructive: destructive,
      needsCheck: false);
}

Map<String, dynamic> clean(Map<String, dynamic> body) => {
      for (final e in body.entries)
        if (!_contextKeys.contains(e.key)) e.key: e.value
    };



