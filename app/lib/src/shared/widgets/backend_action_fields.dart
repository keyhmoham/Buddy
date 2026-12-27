import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../core/utils/capitalized.dart';
import '../../design/tokens/app_icons.dart';

enum BackendFieldType {
  text,
  multiline,
  integer,
  decimal,
  boolean,
  stringList,
  object,
}

class FieldTemplate {
  const FieldTemplate(
    this.name, {
    this.type = BackendFieldType.text,
    this.required = false,
    this.sensitive = false,
    this.ledgerCredits = false,
    this.hint,
  });

  final String name;
  final BackendFieldType type;
  final bool required;
  final bool sensitive;
  final bool ledgerCredits;
  final String? hint;
}

const destructiveWords = <String>{
  'delete',
  'deny',
  'remove',
  'revoke',
  'stop',
  'uninstall',
  'unload',
  'unpublish',
};

const templates = <String, List<FieldTemplate>>{
  'users.account_update': [
    FieldTemplate('account', required: true, hint: 'Account ID'),
    FieldTemplate('handle'),
    FieldTemplate('email'),
    FieldTemplate('role', hint: 'user or admin'),
    FieldTemplate('status'),
    FieldTemplate('profile', type: BackendFieldType.object),
  ],
  'users.account_password': [
    FieldTemplate('account', required: true, hint: 'Account ID'),
    FieldTemplate('password', required: true, sensitive: true),
  ],
  'users.account_delete': [
    FieldTemplate('account', required: true, hint: 'Account ID'),
  ],
  'finance.wallet_mint': [
    FieldTemplate('target', required: true, hint: 'Account ID'),
    FieldTemplate(
      'amount',
      type: BackendFieldType.decimal,
      required: true,
      ledgerCredits: true,
      hint: 'Credits shown to the user',
    ),
    FieldTemplate('reason'),
    FieldTemplate('expires_at', hint: 'Optional RFC 3339 timestamp'),
  ],
  'finance.admin_account': [
    FieldTemplate('account', required: true, hint: 'Account ID'),
    FieldTemplate('limit', type: BackendFieldType.integer),
  ],
  'finance.budget_set': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
    FieldTemplate(
      'cap',
      type: BackendFieldType.decimal,
      required: true,
      ledgerCredits: true,
    ),
  ],
  'finance.purchases_label': [
    FieldTemplate(
      'transaction_ids',
      type: BackendFieldType.stringList,
      required: true,
    ),
    FieldTemplate('sandbox', type: BackendFieldType.boolean, required: true),
  ],
  'finance.payout_resolve': [
    FieldTemplate('payout_id', required: true, hint: 'Payout ID'),
    FieldTemplate('resolution_id', required: true),
    FieldTemplate('status', required: true, hint: 'paid or rejected'),
    FieldTemplate('provider_reference'),
    FieldTemplate('reason', type: BackendFieldType.multiline),
  ],
  'finance.purchase_confirm': [
    FieldTemplate('product_id', required: true),
    FieldTemplate('transaction_id', required: true),
    FieldTemplate('listed_amount', type: BackendFieldType.decimal),
    FieldTemplate('listed_currency'),
  ],
  'finance.credit_request': [
    FieldTemplate('reason',
        type: BackendFieldType.multiline, required: true),
    FieldTemplate('amount_usd', type: BackendFieldType.decimal),
  ],
  'finance.payout_request': [
    FieldTemplate(
      'amount',
      type: BackendFieldType.decimal,
      required: true,
      ledgerCredits: true,
    ),
    FieldTemplate('request_id', required: true),
    FieldTemplate('method', required: true),
    FieldTemplate(
      'destination',
      type: BackendFieldType.object,
      required: true,
    ),
  ],
  'spaces.space_detail': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
    FieldTemplate('admin', type: BackendFieldType.boolean),
  ],
  'spaces.admin_work_log': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
    FieldTemplate('limit', type: BackendFieldType.integer),
  ],
  'spaces.admin_files': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
  ],
  'spaces.space_delete': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
  ],
  'spaces.computer': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
    FieldTemplate(
      'operation',
      required: true,
      hint: 'status, provision, keepalive, sleep, replace or forget_logins',
    ),
  ],
  'spaces.sandbox_files': [
    FieldTemplate('space', required: true, hint: 'Project ID'),
    FieldTemplate(
      'operation',
      required: true,
      hint: 'list, read, write, mkdir, delete, or preview',
    ),
    FieldTemplate('path', required: true),
    FieldTemplate('content', type: BackendFieldType.multiline),
  ],
  'spaces.widget_action': [
    FieldTemplate('space', required: true),
    FieldTemplate('widget', required: true),
    FieldTemplate('action', required: true),
    FieldTemplate('arguments', type: BackendFieldType.object),
  ],
  'spaces.proxy_create': [
    FieldTemplate('space', required: true),
    FieldTemplate('room'),
    FieldTemplate('port', type: BackendFieldType.integer, required: true),
    FieldTemplate('title'),
    FieldTemplate('preserve_path', type: BackendFieldType.boolean),
  ],
  'spaces.proxy_open': [
    FieldTemplate('proxy', required: true, hint: 'Preview/proxy ID'),
  ],
  'spaces.proxy_delete': [
    FieldTemplate('proxy', required: true, hint: 'Preview/proxy ID'),
  ],
  'spaces.desktop_install': [FieldTemplate('space', required: true)],
  'spaces.desktop_uninstall': [FieldTemplate('space', required: true)],
  'bots.bot_create': [
    FieldTemplate('name', required: true),
    FieldTemplate('kind', hint: 'agent or tool (an app)'),
    FieldTemplate('vm_type', hint: 'Agents run on the agent runtime (harness)'),
    FieldTemplate('image_ref'),
    FieldTemplate('spec_yml', type: BackendFieldType.multiline),
    FieldTemplate('resources', type: BackendFieldType.object),
    FieldTemplate('cost', type: BackendFieldType.object),
    FieldTemplate('env', type: BackendFieldType.object, sensitive: true),
    FieldTemplate('args', type: BackendFieldType.stringList),
    FieldTemplate('frontend', type: BackendFieldType.multiline),
    FieldTemplate('frontend_ref'),
    FieldTemplate('entities', type: BackendFieldType.object),
    FieldTemplate('description', type: BackendFieldType.multiline),
    FieldTemplate('instructions', type: BackendFieldType.multiline),
    FieldTemplate('provider'),
    FieldTemplate('model'),
    FieldTemplate('max_tokens', type: BackendFieldType.integer),
    FieldTemplate('allowed_tools', type: BackendFieldType.stringList),
    FieldTemplate('max_turns', type: BackendFieldType.integer),
    FieldTemplate(
      'skills',
      type: BackendFieldType.stringList,
      hint: 'JSON list of skill objects',
    ),
    FieldTemplate('module'),
    FieldTemplate('widget_dsl', type: BackendFieldType.multiline),
  ],
  'bots.bot_edit': [
    FieldTemplate('bot', required: true, hint: 'Agent ID'),
    FieldTemplate('name'),
    FieldTemplate('instructions', type: BackendFieldType.multiline),
    FieldTemplate('provider'),
    FieldTemplate('model'),
    FieldTemplate('cost', type: BackendFieldType.object),
    FieldTemplate('descriptor', type: BackendFieldType.object),
    FieldTemplate('descriptor_patch',
        type: BackendFieldType.object,
        hint: 'Partial descriptor merge (avatar, description, …)'),
  ],
  'bots.bot_delete': [FieldTemplate('bot', required: true, hint: 'Agent ID')],
  'market.publish': [
    FieldTemplate('bot', required: true, hint: 'Agent or app ID'),
    FieldTemplate('type', required: true, hint: 'agent or tool (an app)'),
    FieldTemplate('name'),
    FieldTemplate('description', type: BackendFieldType.multiline),
    FieldTemplate(
      'price',
      type: BackendFieldType.decimal,
      ledgerCredits: true,
    ),
    FieldTemplate('category'),
    FieldTemplate('image_ref'),
  ],
  'market.approve': [
    FieldTemplate('listing', hint: 'Listing ID (or supply bot)'),
    FieldTemplate('bot', hint: 'Bot ID (or supply listing)'),
  ],
  'market.deny': [
    FieldTemplate('listing', hint: 'Listing ID (or supply bot)'),
    FieldTemplate('bot', hint: 'Bot ID (or supply listing)'),
    FieldTemplate('reason', type: BackendFieldType.multiline),
  ],
  'market.unpublish': [FieldTemplate('listing', required: true)],
  'tools.mcp_register': [
    FieldTemplate('name', required: true),
    FieldTemplate('url', required: true),
    FieldTemplate('auth', hint: 'Empty for shared credentials or user'),
    FieldTemplate('token', sensitive: true),
    FieldTemplate('headers', type: BackendFieldType.object, sensitive: true),
    FieldTemplate('descriptor', type: BackendFieldType.object),
    FieldTemplate('listed', type: BackendFieldType.boolean),
  ],
  'tools.mcp_update': [
    FieldTemplate('bot', required: true, hint: 'App ID'),
    FieldTemplate('url'),
    FieldTemplate('token', sensitive: true),
    FieldTemplate('headers', type: BackendFieldType.object, sensitive: true),
    FieldTemplate('auth', hint: 'Empty for shared credentials or user'),
  ],
  'tools.mcp_delete': [FieldTemplate('bot', required: true, hint: 'App ID')],
  'tools.mcp_oauth_get': [
    FieldTemplate('bot', required: true, hint: 'App ID'),
  ],
  'tools.mcp_oauth_set': [
    FieldTemplate('bot', required: true, hint: 'App ID'),
    FieldTemplate('client_id', required: true),
    FieldTemplate('client_secret', sensitive: true),
    FieldTemplate('authorization_endpoint'),
    FieldTemplate('token_endpoint'),
    FieldTemplate('scopes', hint: 'Space- or comma-separated scopes'),
    FieldTemplate('params', hint: 'name=value&other=value'),
  ],
  'tools.oauth_prepare': [
    FieldTemplate('bot', hint: 'App ID'),
    FieldTemplate('url', hint: 'MCP server address when the app is omitted'),
    FieldTemplate('redirect_uri', required: true),
    FieldTemplate('client_id'),
    FieldTemplate('client_secret', sensitive: true),
  ],
  'tools.oauth_exchange': [
    FieldTemplate('state', required: true, sensitive: true),
    FieldTemplate('code', required: true, sensitive: true),
  ],
  'tools.invoke': [
    FieldTemplate('bot', required: true, hint: 'App ID'),
    FieldTemplate('space', required: true),
    FieldTemplate('function', required: true),
    FieldTemplate('payload', type: BackendFieldType.object),
    FieldTemplate('room'),
  ],
  'tools.connection_set': [
    FieldTemplate('bot', required: true, hint: 'App ID'),
    FieldTemplate('space', required: true),
    FieldTemplate('token', sensitive: true),
    FieldTemplate('refresh_token', sensitive: true),
    FieldTemplate('expires_at', hint: 'RFC 3339 timestamp'),
    FieldTemplate('grant', sensitive: true, hint: 'OAuth exchange state'),
  ],
  'talent.create': [
    FieldTemplate('space', required: true),
    FieldTemplate('recipient', required: true),
    FieldTemplate(
      'amount',
      type: BackendFieldType.decimal,
      required: true,
      ledgerCredits: true,
    ),
    FieldTemplate('message', type: BackendFieldType.multiline),
    FieldTemplate('request_id', required: true),
  ],
  'talent.list_project': [FieldTemplate('space', required: true)],
  'talent.respond': [
    FieldTemplate('id', required: true, hint: 'Offer ID'),
    FieldTemplate('status', required: true, hint: 'accepted or declined'),
  ],
  'admin.plugins_load': [
    FieldTemplate('name', hint: 'Registered module name'),
    FieldTemplate('path', hint: 'Or a native module path'),
    FieldTemplate('config', type: BackendFieldType.object),
  ],
  'admin.plugins_unload': [FieldTemplate('name', required: true)],
  'admin.plugins_stop': [FieldTemplate('name', required: true)],
  'admin.plugins_set_active': [
    FieldTemplate(
      'category',
      required: true,
      hint: 'database, cache, network, filesystem, or vmm',
    ),
    FieldTemplate('plugin', required: true),
  ],
  'routines.create': [
    FieldTemplate('space', required: true),
    FieldTemplate('room'),
    FieldTemplate('name'),
    FieldTemplate('type', required: true),
    FieldTemplate('target'),
    FieldTemplate('task', type: BackendFieldType.multiline, required: true),
    FieldTemplate('delay_sec', type: BackendFieldType.integer),
    FieldTemplate('interval_sec', type: BackendFieldType.integer),
    FieldTemplate('at', hint: 'Daily time, for example 09:00'),
    FieldTemplate('timezone', hint: 'IANA timezone'),
  ],
  'routines.get': [FieldTemplate('routine', required: true)],
  'routines.update': [
    FieldTemplate('routine', required: true),
    FieldTemplate('name'),
    FieldTemplate('target'),
    FieldTemplate('task', type: BackendFieldType.multiline),
    FieldTemplate('delay_sec', type: BackendFieldType.integer),
    FieldTemplate('interval_sec', type: BackendFieldType.integer),
  ],
  'routines.pause': [FieldTemplate('routine', required: true)],
  'routines.resume': [FieldTemplate('routine', required: true)],
  'routines.delete': [FieldTemplate('routine', required: true)],
  'auth.profile_update': [
    FieldTemplate('handle'),
    FieldTemplate('email'),
    FieldTemplate('profile', type: BackendFieldType.object),
    FieldTemplate('current_password', sensitive: true),
    FieldTemplate('password', sensitive: true),
  ],
  'auth.send_verification': [FieldTemplate('email', required: true)],
  'auth.resend_verification': [FieldTemplate('email', required: true)],
  'auth.verify_email': [
    FieldTemplate('email', required: true),
    FieldTemplate('code', required: true),
    FieldTemplate('password', sensitive: true),
  ],
  'auth.account_delete': [
    FieldTemplate('confirmation', required: true, hint: 'DELETE'),
  ],
  'users.metadata_public': [
    FieldTemplate('paths', type: BackendFieldType.stringList, required: true),
  ],
  'users.file_upload': [
    FieldTemplate('name', required: true),
    FieldTemplate('mime'),
    FieldTemplate('meta_path'),
    FieldTemplate('data', type: BackendFieldType.multiline, required: true),
    FieldTemplate('public', type: BackendFieldType.boolean),
  ],
  'users.file_delete': [FieldTemplate('file', required: true)],
  'users.dm_list': [
    FieldTemplate('peer', required: true),
    FieldTemplate('limit', type: BackendFieldType.integer),
  ],
  'users.dm_send': [
    FieldTemplate('to', required: true, hint: 'Account or agent ID'),
    FieldTemplate('body', type: BackendFieldType.multiline, required: true),
  ],
  'users.push_register': [
    FieldTemplate('token', required: true, sensitive: true),
    FieldTemplate('platform', required: true, hint: 'ios'),
    FieldTemplate(
      'environment',
      required: true,
      hint: 'development or production',
    ),
  ],
  'users.push_unregister': [
    FieldTemplate('token', required: true, sensitive: true),
  ],
  'usage.summary': [
    FieldTemplate('space'),
    FieldTemplate('limit', type: BackendFieldType.integer),
  ],
  'usage.list': [
    FieldTemplate('space'),
    FieldTemplate('limit', type: BackendFieldType.integer),
    FieldTemplate('offset', type: BackendFieldType.integer),
  ],
  'usage.model_summary': [FieldTemplate('space')],
  'spaces.invitation_accept': [FieldTemplate('invitation', required: true)],
  'spaces.invitation_decline': [FieldTemplate('invitation', required: true)],
  'llm.llm_provider_set': [
    FieldTemplate('id', hint: 'Leave empty to create'),
    FieldTemplate('name'),
    FieldTemplate('kind', required: true),
    FieldTemplate('base_url'),
    FieldTemplate('api_key', sensitive: true),
    FieldTemplate('enabled', type: BackendFieldType.boolean),
    FieldTemplate('is_default', type: BackendFieldType.boolean),
    FieldTemplate(
      'models',
      type: BackendFieldType.stringList,
      required: true,
      hint: 'JSON list of model objects',
    ),
    FieldTemplate('image_model'),
    FieldTemplate(
      'image_price',
      type: BackendFieldType.decimal,
      ledgerCredits: true,
    ),
  ],
  'llm.llm_provider_delete': [
    FieldTemplate('id', required: true, hint: 'Provider ID'),
  ],
  'llm.llm_decision_set': [
    FieldTemplate('enabled', type: BackendFieldType.boolean, required: true),
    FieldTemplate('provider_id'),
    FieldTemplate('model_id'),
  ],
  'llm.llm_memory_set': [
    FieldTemplate('chat_provider_id'),
    FieldTemplate('chat_model_id'),
    FieldTemplate('embedding_provider_id'),
    FieldTemplate('embedding_model_id'),
  ],
};

BackendFieldType inferType(String name, Object? value) {
  if (value is bool) return BackendFieldType.boolean;
  if (value is int) return BackendFieldType.integer;
  if (value is double || value is num) return BackendFieldType.decimal;
  if (value is List) return BackendFieldType.stringList;
  if (value is Map) return BackendFieldType.object;
  final key = name.toLowerCase();
  if (key.contains('password') ||
      key.contains('token') ||
      key.contains('secret') ||
      key.contains('api_key')) {
    return BackendFieldType.text;
  }
  if (key == 'content' ||
      key.contains('description') ||
      key.contains('instructions') ||
      key == 'prompt' ||
      key == 'reason' ||
      key == 'note') {
    return BackendFieldType.multiline;
  }
  if (key == 'limit' || key == 'offset' || key == 'port') {
    return BackendFieldType.integer;
  }
  if (key == 'amount' || key == 'cap' || key.contains('price')) {
    return BackendFieldType.decimal;
  }
  return BackendFieldType.text;
}

const actionTitles = <String, String>{
  'users.account_update': 'Edit user',
  'users.account_password': 'Set user password',
  'users.account_delete': 'Delete user',
  'finance.wallet_mint': 'Grant credits',
  'finance.budget_set': 'Set project budget',
  'finance.purchases_label': 'Update purchase environment',
  'finance.payout_resolve': 'Resolve payout',
  'spaces.space_delete': 'Delete project',
  'spaces.computer': 'Computer operation',
  'spaces.sandbox_files': 'Workspace file',
  'spaces.proxy_create': 'Publish a preview',
  'bots.bot_create': 'Create agent',
  'bots.bot_edit': 'Edit agent',
  'bots.bot_delete': 'Delete agent',
  'market.publish': 'Publish marketplace listing',
  'market.approve': 'Approve listing',
  'market.deny': 'Deny listing',
  'market.unpublish': 'Unpublish listing',
  'tools.mcp_register': 'Add an app',
  'tools.mcp_update': 'Edit app',
  'tools.mcp_delete': 'Delete app',
  'tools.mcp_oauth_set': 'Configure app sign-in',
  'tools.connection_set': 'Connect an app',
  'finance.purchase_confirm': 'Confirm credit purchase',
  'finance.payout_request': 'Request payout',
  'auth.profile_update': 'Edit profile',
  'auth.account_delete': 'Delete account',
  'routines.create': 'Create routine',
  'routines.update': 'Edit routine',
};

const actionDescriptions = <String, String>{
  'users.account_update': 'Update this person’s identity, role, and access.',
  'finance.wallet_mint': 'Add expiring or permanent credits to this wallet.',
  'finance.budget_set': 'Set the maximum credits this project may spend.',
  'finance.payout_resolve':
      'Record the external payment confirmation or return the reserved funds.',
  'bots.bot_create':
      'Choose the model, public details, price, and working instructions.',
  'bots.bot_edit': 'Update the agent’s model, price, and instructions.',
  'market.publish':
      'Set how this item appears and what it costs in the market.',
  'tools.mcp_register':
      'Connect an app\'s MCP server and its shared credentials.',
  'spaces.proxy_create':
      'Publish a sandbox port behind a secure project preview link.',
  'finance.payout_request':
      'The requested amount is reserved until an operator resolves it.',
  'auth.account_delete': 'This permanently removes your account and access.',
};

const fieldChoices = <String, List<String>>{
  'users.account_update.role': ['user', 'admin'],
  'users.account_update.status': ['active', 'disabled'],
  'finance.payout_resolve.status': ['paid', 'rejected'],
  'bots.bot_create.kind': ['agent', 'tool'],
  'market.publish.type': ['agent', 'tool'],
  'spaces.computer.operation': [
    'status',
    'provision',
    'keepalive',
    'sleep',
    'replace',
  ],
  'spaces.sandbox_files.operation': [
    'list',
    'read',
    'write',
    'mkdir',
    'delete',
    'preview',
  ],
  'talent.respond.status': ['accepted', 'declined'],
  'routines.create.type': ['delayed', 'periodic'],
  'users.push_register.environment': ['development', 'production'],
  'admin.plugins_set_active.category': [
    'database',
    'cache',
    'network',
    'filesystem',
    'vmm',
  ],
};

String humanLabel(String name) {
  final overrides = <String, String>{
    'account': appL10n.user,
    'target': appL10n.user,
    'space': appL10n.project,
    'bot': appL10n.agentOrApp,
    'listing': appL10n.listing,
    'payout_id': appL10n.payout,
    'provider_reference': appL10n.externalProviderConfirmationReference,
    'resolution_id': appL10n.resolutionId,
    'api_key': appL10n.apiKey,
    'client_id': appL10n.clientId,
    'client_secret': appL10n.clientSecret,
    'base_url': appL10n.baseUrl,
    'image_ref': appL10n.image,
    'per_minute': appL10n.creditsPerMinute,
    'max_tokens': appL10n.maximumTokens,
    'max_turns': appL10n.maximumTurns,
    'allowed_tools': appL10n.allowedAppsAndFunctions,
    'transaction_ids': appL10n.transactions,
    'expires_at': appL10n.expiresAt,
    'meta_path': appL10n.profileLocation,
  };
  if (overrides[name] case final label?) return label;
  final words = name.replaceAll('_', ' ');
  return words.isEmpty
      ? appL10n.field
      : capitalized(words);
}

/// Field names that identify the record an action works on. When the screen
/// already supplies one it is passed through instead of shown as a field.
const identifiers = {
  'account',
  'target',
  'space',
  'bot',
  'listing',
  'proxy',
  'routine',
  'invitation',
  'file',
  'payout_id',
  'id',
  'room',
  'widget',
  'peer',
  'resolution_id',
  'confirmation',
};

/// Objects whose shape is free-form; everything else that is a flat map is
/// edited as name/value rows.
const structuredObjects = {
  'arguments',
  'payload',
  'descriptor',
  'config',
  'entities',
  'resources',
  'cost',
  'profile',
};

const actionIcons = <String, IconData>{
  'users': AppIcons.person,
  'finance': AppIcons.wallet,
  'spaces': AppIcons.boxes,
  'bots': AppIcons.bot,
  'market': AppIcons.store,
  'tools': AppIcons.wrench,
  'talent': AppIcons.idCard,
  'admin': AppIcons.shieldUser,
  'routines': AppIcons.clock,
  'auth': AppIcons.userRoundCog,
  'usage': AppIcons.chartLine,
  'llm': AppIcons.brain,
};

class Field {
  Field({
    required this.name,
    required this.type,
    required this.required,
    required this.sensitive,
    required this.ledgerCredits,
    required this.hidden,
    required this.fromInitialBody,
    required this.value,
    this.hint,
  }) : text = TextEditingController(
         text: value is String || value is num ? '$value' : '',
       );

  final String name;
  final BackendFieldType type;
  final bool required;
  final bool sensitive;
  final bool ledgerCredits;
  final bool hidden;
  final bool fromInitialBody;
  final String? hint;

  /// The value of non-text editors (switches, chips, pickers, lists, maps).
  dynamic value;
  final TextEditingController text;
}
