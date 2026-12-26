import 'package:flutter/material.dart';
import '../../../shared/app_dependencies.dart';
import 'admin_trust_pages.dart';
import '../../../design/tokens/app_icons.dart';
import 'admin_ai_email_pages.dart';

class AdminCall {
  const AdminCall(this.namespace, this.action, [this.body = const {}]);
  final String namespace;
  final String action;
  final Map<String, dynamic> body;
  String get label => '$namespace.$action';
}

class AdminPage {
  const AdminPage(
    this.label,
    this.hint,
    this.icon,
    this.selectedIcon, {
    this.calls = const [],
    this.actions = const [],
    this.providers = false,
    this.custom,
  });
  final String label;
  final String hint;
  final IconData icon;
  final IconData selectedIcon;
  final List<AdminCall> calls;
  final List<AdminCall> actions;
  final bool providers;

  /// A page that loads and saves on its own.
  final Widget Function(AppDependencies deps)? custom;

  /// Whether the page leaves loading to itself.
  bool get standalone => providers || custom != null;
}

class AdminSection {
  const AdminSection(this.label, this.pages);
  final String label;
  final List<AdminPage> pages;
}

/// Every page of the console, in the order of its menu.
const adminSections = <AdminSection>[
  AdminSection('Operate', [
    AdminPage(
      'Overview',
      'What needs attention',
      AppIcons.layoutDashboard,
      AppIcons.layoutDashboard,
      calls: [
        AdminCall('admin', 'stats'),
        AdminCall('admin', 'health'),
        AdminCall('admin', 'runs_list'),
        AdminCall('admin', 'node_stats'),
        AdminCall('finance', 'payouts_list'),
        AdminCall('market', 'catalog', {'status': 'all'}),
      ],
    ),
    AdminPage(
      'Users',
      'Accounts, wallets and roles',
      AppIcons.people,
      AppIcons.people,
      calls: [AdminCall('users', 'accounts_list'), AdminCall('admin', 'admins_list')],
      actions: [
        AdminCall('users', 'account_update'),
        AdminCall('users', 'account_password'),
        AdminCall('users', 'account_delete'),
        AdminCall('finance', 'wallet_mint'),
        AdminCall('finance', 'admin_account'),
      ],
    ),
    AdminPage(
      'Projects',
      'Workspaces, machines and spend',
      AppIcons.folder,
      AppIcons.folder,
      calls: [
        AdminCall('spaces', 'space_list_all'),
        AdminCall('admin', 'admins_list'),
      ],
      actions: [
        AdminCall('spaces', 'space_detail', {'admin': true}),
        AdminCall('spaces', 'admin_work_log'),
        AdminCall('spaces', 'admin_files'),
        AdminCall('spaces', 'space_delete'),
        AdminCall('finance', 'budget_set'),
      ],
    ),
    AdminPage(
      'Chat reports',
      'Messages and chats people reported',
      AppIcons.flag,
      AppIcons.flag,
      calls: [
        AdminCall('users', 'admin_chat_reports', {'status': 'open'}),
      ],
      actions: [AdminCall('users', 'admin_chat_report_resolve')],
    ),
    AdminPage(
      'Post reports',
      'Feed posts people reported',
      AppIcons.circleAlert,
      AppIcons.circleAlert,
      calls: [
        AdminCall('posts', 'admin_post_reports', {'status': 'open'}),
      ],
      actions: [AdminCall('posts', 'admin_post_report_resolve')],
    ),
  ]),
  AdminSection('Catalog', [
    AdminPage(
      'Agents',
      'Create, price and approve agents',
      AppIcons.bot,
      AppIcons.bot,
      calls: [
        AdminCall('admin', 'bots_list'),
        AdminCall('bots', 'agent_samples'),
        AdminCall('market', 'catalog', {'status': 'all'}),
        AdminCall('market', 'stats'),
      ],
      actions: [
        AdminCall('bots', 'agent_import_samples'),
        AdminCall('bots', 'bot_create'),
        AdminCall('bots', 'bot_edit'),
        AdminCall('bots', 'bot_delete'),
        AdminCall('market', 'publish'),
        AdminCall('market', 'approve'),
        AdminCall('market', 'deny'),
        AdminCall('market', 'unpublish'),
      ],
    ),
    AdminPage(
      'Apps',
      'Apps, MCP servers and what they cost',
      AppIcons.layoutGrid,
      AppIcons.layoutGrid,
      calls: [
        AdminCall('admin', 'bots_list'),
        AdminCall('tools', 'mcp_directory_list'),
        AdminCall('market', 'catalog', {'status': 'all'}),
      ],
      actions: [
        AdminCall('tools', 'mcp_register'),
        AdminCall('tools', 'mcp_update'),
        AdminCall('tools', 'mcp_delete'),
        AdminCall('tools', 'mcp_oauth_get'),
        AdminCall('tools', 'mcp_oauth_set'),
        AdminCall('market', 'publish'),
        AdminCall('market', 'unpublish'),
      ],
    ),
    AdminPage(
      'Connector apps',
      'Google, Composio and Arcade, in the Apps catalog',
      AppIcons.hub,
      AppIcons.hub,
      custom: adminConnectorAppsPage,
    ),
    AdminPage(
      'Talent',
      'People listed for hire',
      AppIcons.idCard,
      AppIcons.idCard,
      calls: [AdminCall('users', 'accounts_list'), AdminCall('talent', 'list_mine')],
      actions: [AdminCall('users', 'account_update')],
    ),
    AdminPage(
      'Talent requests',
      'Jobs people post and partner keys',
      AppIcons.briefcase,
      AppIcons.briefcase,
      calls: [
        AdminCall('talent', 'admin_requests'),
        AdminCall('talent', 'partner_keys'),
      ],
      actions: [
        AdminCall('talent', 'admin_request_status'),
        AdminCall('talent', 'partner_key_create'),
        AdminCall('talent', 'partner_key_revoke'),
      ],
    ),
  ]),
  AdminSection('Money', [
    AdminPage(
      'Finance · Overview',
      'Revenue, costs and reconciliation',
      AppIcons.wallet,
      AppIcons.wallet,
      calls: [
        AdminCall('finance', 'overview'),
        AdminCall('finance', 'costs'),
        AdminCall('finance', 'provider_costs'),
        AdminCall('finance', 'reconcile'),
      ],
    ),
    AdminPage(
      'Finance · Purchases',
      'Store transactions and environments',
      AppIcons.receiptText,
      AppIcons.receiptText,
      calls: [AdminCall('finance', 'purchases_list')],
      actions: [AdminCall('finance', 'purchases_label')],
    ),
    AdminPage(
      'Finance · Payouts',
      'Review and resolve payout requests',
      AppIcons.banknote,
      AppIcons.banknote,
      calls: [AdminCall('finance', 'payouts_list')],
      actions: [AdminCall('finance', 'payout_resolve')],
    ),
    AdminPage(
      'Developer API',
      'Organizations, platforms and requests',
      AppIcons.code,
      AppIcons.code,
      calls: [
        AdminCall('developer', 'admin_orgs'),
        AdminCall('developer', 'admin_logs', {'limit': 100}),
        AdminCall('developer', 'admin_platforms'),
      ],
      actions: [
        AdminCall('developer', 'admin_org'),
        AdminCall('developer', 'admin_platform_access'),
      ],
    ),
  ]),
  AdminSection('AI', [
    AdminPage(
      'Providers',
      'Endpoints and API keys',
      AppIcons.keyRound,
      AppIcons.keyRound,
      providers: true,
    ),
    AdminPage(
      'Models',
      'Model list and token prices',
      AppIcons.brain,
      AppIcons.brain,
      calls: [AdminCall('llm', 'llm_providers_list')],
      actions: [
        AdminCall('llm', 'llm_provider_set'),
        AdminCall('llm', 'llm_import_vercel'),
      ],
    ),
    AdminPage(
      'Decision model',
      'App selection and work decisions',
      AppIcons.split,
      AppIcons.split,
      calls: [AdminCall('llm', 'llm_decision_get')],
      actions: [AdminCall('llm', 'llm_decision_set')],
    ),
    AdminPage(
      'Image model',
      'What agents make images with',
      AppIcons.image,
      AppIcons.image,
      calls: [AdminCall('llm', 'llm_image_get')],
      actions: [AdminCall('llm', 'llm_image_set')],
    ),
    AdminPage(
      'Voice',
      'Speech and transcription for Talk',
      AppIcons.speech,
      AppIcons.speech,
      calls: [AdminCall('llm', 'llm_voice_get')],
      actions: [AdminCall('llm', 'llm_voice_set')],
    ),
    AdminPage(
      'Memory models',
      'Learning and semantic recall',
      AppIcons.brain,
      AppIcons.brain,
      calls: [AdminCall('llm', 'llm_memory_get')],
      actions: [AdminCall('llm', 'llm_memory_set')],
    ),
    AdminPage(
      'AI log',
      'What people asked their Decillion assistant',
      AppIcons.scrollText,
      AppIcons.scrollText,
      custom: adminAILogPage,
    ),
    AdminPage(
      'Email templates',
      'Site emails and wording',
      AppIcons.mail,
      AppIcons.mail,
      custom: adminEmailTemplatesPage,
    ),
  ]),
  AdminSection('Governance', [
    AdminPage(
      'Host access',
      'Agents on people\'s own computers (off by default)',
      AppIcons.monitor,
      AppIcons.monitor,
      custom: adminHostAccessPage,
    ),
  ]),
  AdminSection('Channels', [
    AdminPage(
      'Slack, Teams, SMS',
      'Where people reach their agents',
      AppIcons.messagesSquare,
      AppIcons.messagesSquare,
      custom: adminChannelsPage,
    ),
  ]),
  AdminSection('Enterprise', [
    AdminPage(
      'Single sign-on',
      'OpenID Connect providers',
      AppIcons.shieldCheck,
      AppIcons.shieldCheck,
      custom: adminSsoPage,
    ),
    AdminPage(
      'Directory',
      'SCIM, organizations and workload identity',
      AppIcons.building2,
      AppIcons.building2,
      custom: adminDirectoryPage,
    ),
  ]),
  AdminSection('System', [
    AdminPage(
      'Health',
      'Deployment checklist',
      AppIcons.activity,
      AppIcons.activity,
      calls: [AdminCall('admin', 'health'), AdminCall('admin', 'plugins_health')],
    ),
    AdminPage(
      'Node · Host',
      'Host, mesh and live telemetry',
      AppIcons.server,
      AppIcons.server,
      calls: [
        AdminCall('admin', 'node_stats'),
        AdminCall('admin', 'telemetry'),
        AdminCall('federation', 'node_info'),
        AdminCall('federation', 'nodes_list'),
      ],
    ),
    AdminPage(
      'Node · Modules',
      'Runtime modules and active adapters',
      AppIcons.puzzle,
      AppIcons.puzzle,
      calls: [
        AdminCall('admin', 'plugins_list'),
        AdminCall('admin', 'plugins_health'),
        AdminCall('admin', 'wiring'),
      ],
      actions: [
        AdminCall('admin', 'plugins_load'),
        AdminCall('admin', 'plugins_unload'),
        AdminCall('admin', 'plugins_stop'),
        AdminCall('admin', 'plugins_set_active'),
      ],
    ),
    AdminPage(
      'Node · Logs',
      'Server event stream',
      AppIcons.newspaper,
      AppIcons.newspaper,
      calls: [
        AdminCall('admin', 'logs', {'limit': 500}),
      ],
    ),
    AdminPage(
      'Sandboxes',
      'Machines running at the provider',
      AppIcons.monitor,
      AppIcons.monitor,
      calls: [AdminCall('spaces', 'admin_sandboxes')],
      actions: [AdminCall('spaces', 'admin_terminate_sandbox')],
    ),
    AdminPage(
      'Storage',
      'Volumes and project files',
      AppIcons.database,
      AppIcons.database,
      calls: [AdminCall('spaces', 'admin_storage')],
    ),
    AdminPage(
      'Settings · Pricing',
      'Runtime and resource rates',
      AppIcons.tag,
      AppIcons.tag,
      calls: [AdminCall('settings', 'get')],
      actions: [
        AdminCall('settings', 'update', {'pricing': <String, dynamic>{}}),
      ],
    ),
    AdminPage(
      'Settings · Machine',
      'Computer size, reserve and ceiling',
      AppIcons.cpu,
      AppIcons.cpu,
      calls: [AdminCall('settings', 'get')],
      actions: [
        AdminCall('settings', 'update', {'machine': <String, dynamic>{}}),
      ],
    ),
    AdminPage(
      'Settings · Agentic engine',
      'What every agent on this node runs on',
      AppIcons.brain,
      AppIcons.brain,
      calls: [AdminCall('settings', 'get')],
      actions: [
        AdminCall('settings', 'update', {'agentic_engine': ''}),
      ],
    ),
    AdminPage(
      'Settings · Agent instructions',
      'Universal system instructions',
      AppIcons.fileText,
      AppIcons.fileText,
      calls: [AdminCall('settings', 'get')],
      actions: [
        AdminCall('settings', 'update', {'universal_system_prompt': ''}),
      ],
    ),
    AdminPage(
      'Settings · Categories',
      'Marketplace categories',
      AppIcons.shapes,
      AppIcons.shapes,
      calls: [AdminCall('settings', 'get')],
      actions: [
        AdminCall('settings', 'update', {'categories': <String>[]}),
      ],
    ),
  ]),
];
