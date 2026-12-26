import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../shared/app_dependencies.dart';
import '../../tools/presentation/connect/mcp_sign_in.dart';
import 'admin_ai_email_pages.dart';
import 'admin_forms.dart';
import 'admin_navigation.dart';
import 'admin_page_content.dart';
import 'admin_sections.dart';
import 'admin_trust_pages.dart';
import 'admin_widgets.dart';
import 'llm_providers_tab.dart';

typedef JsonMap = Map<String, dynamic>;

/// Complete platform administration console. Its hierarchy mirrors the web
/// console and every card talks to the backend action used by that page.
class AdminScreen extends StatefulWidget {
  const AdminScreen({super.key, required this.dependencies});
  final AppDependencies dependencies;

  @override
  State<AdminScreen> createState() => AdminScreenState();
}

class AdminScreenState extends State<AdminScreen> {
  static const sections = <AdminSection>[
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

  int section = 0;
  int page = 0;
  bool loading = false;
  Map<String, dynamic> results = const {};

  /// Request bodies a page set for its calls (a finance period, say), by
  /// call label. They last until the admin leaves the page.
  final queries = <String, Map<String, dynamic>>{};

  /// Bumped whenever the visible page changes so responses that arrive for a
  /// page the admin already left are dropped.
  int _generation = 0;
  Future<void>? _refreshing;

  AdminPage get current => sections[section].pages[page];

  @override
  void initState() {
    super.initState();
    load();
  }

  /// Loads the current page from scratch. The spinner is only shown here,
  /// when there is nothing on screen yet.
  Future<void> load() async {
    final selected = current;
    final generation = ++_generation;
    _refreshing = null;
    if (selected.standalone) return;
    setState(() {
      loading = true;
      results = const {};
    });
    await _fetch(selected, generation, keepOnError: false);
    if (!mounted || generation != _generation) return;
    setState(() => loading = false);
  }

  /// Refreshes the current page in place. Data already on screen stays
  /// visible and every call updates only its own panel when it returns, so
  /// live pages never fall back to the loading state. Overlapping requests
  /// (timer ticks, pull to refresh, the refresh button) share one round trip;
  /// [afterChange] waits for one already in flight and fetches again so the
  /// result of a mutation is never missed.
  Future<void> refresh({bool background = false, bool afterChange = false}) {
    if (current.standalone) return Future.value();
    if (loading) return Future.value();
    final pending = _refreshing;
    if (pending != null) {
      return afterChange ? pending.then((_) => refresh()) : pending;
    }
    late final Future<void> next;
    next = _fetch(current, _generation, keepOnError: background).whenComplete(
      () {
        if (identical(_refreshing, next)) _refreshing = null;
      },
    );
    return _refreshing = next;
  }

  Future<void> _fetch(
    AdminPage selected,
    int generation, {
    required bool keepOnError,
  }) async {
    await Future.wait(
      selected.calls.map((call) async {
        dynamic value;
        try {
          value = await widget.dependencies.service.invokeAction(
            call.namespace,
            call.action,
            body: {...call.body, ...?queries[call.label]},
            timeout: const Duration(minutes: 3),
          );
        } catch (error) {
          // A missed background tick keeps the last good data instead of
          // replacing a working panel with an error.
          final previous = results[call.label];
          if (keepOnError && previous != null && !_isError(previous)) return;
          value = {'error': '$error'};
        }
        if (!mounted || generation != _generation) return;
        // Unchanged responses leave the panel untouched.
        if (results.containsKey(call.label) &&
            _jsonEquals(results[call.label], value)) {
          return;
        }
        setState(() => results = {...results, call.label: value});
      }),
    );
  }

  static bool _isError(dynamic value) =>
      value is Map && value.containsKey('error');

  static bool _jsonEquals(dynamic a, dynamic b) {
    if (identical(a, b)) return true;
    if (a is Map && b is Map) {
      if (a.length != b.length) return false;
      for (final key in a.keys) {
        if (!b.containsKey(key) || !_jsonEquals(a[key], b[key])) return false;
      }
      return true;
    }
    if (a is List && b is List) {
      if (a.length != b.length) return false;
      for (var i = 0; i < a.length; i++) {
        if (!_jsonEquals(a[i], b[i])) return false;
      }
      return true;
    }
    return a == b;
  }

  void select(int nextSection, int nextPage) {
    setState(() {
      section = nextSection;
      page = nextPage;
      queries.clear();
    });
    load();
  }

  /// Re-requests [label] with [body] merged into its request.
  Future<void> setQuery(String label, Map<String, dynamic> body) {
    setState(() => queries[label] = body);
    return refresh(afterChange: true);
  }

  void _toast(String message, {bool error = false}) {
    final scheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                error
                    ? AppIcons.circleAlert
                    : AppIcons.circleCheck,
                color: error ? scheme.errorContainer : scheme.inversePrimary,
                size: context.iconSize(20),
              ),
              SizedBox(width: context.space(12)),
              Expanded(child: AdminText(message)),
            ],
          ),
        ),
      );
  }

  static String _errorText(Object error) => '$error'.replaceFirst(
    RegExp(r'^(Exception|BuddyException|ApiException):\s*'),
    '',
  );

  static int _importCount(Object? value, String key) {
    final v = value is Map ? value[key] : null;
    return v is num ? v.toInt() : 0;
  }

  Future<void> runAction(AdminCall call) async {
    final body = await showAdminActionForm(
      context,
      namespace: call.namespace,
      action: call.action,
      initialBody: call.body,
      lookup: (namespace, action, body) =>
          widget.dependencies.service.invokeAction(
            namespace,
            action,
            body: body,
            timeout: const Duration(minutes: 1),
          ),
    );
    if (body == null || !mounted) return;
    try {
      var value = await widget.dependencies.service.invokeAction(
        call.namespace,
        call.action,
        body: body,
        timeout: const Duration(minutes: 10),
      );
      String? summary;
      if (call.namespace == 'bots' && call.action == 'agent_import_samples') {
        // One call imports for a bounded time; carry on until nothing is left.
        var added = _importCount(value, 'added');
        var failed = _importCount(value, 'failed');
        var remaining = _importCount(value, 'remaining');
        for (var round = 0; round < 40 && remaining > 0 && mounted; round++) {
          final before = added;
          value = await widget.dependencies.service.invokeAction(
            call.namespace,
            call.action,
            body: body,
            timeout: const Duration(minutes: 10),
          );
          added += _importCount(value, 'added');
          failed += _importCount(value, 'failed');
          remaining = _importCount(value, 'remaining');
          if (added == before) break;
        }
        summary = 'Added $added agent${added == 1 ? '' : 's'}'
            '${failed > 0 ? ', $failed failed' : ''}'
            '${remaining > 0 ? ', $remaining left (run import again)' : ''}';
      }
      if (!mounted) return;
      setState(() => results = {...results, call.label: value});
      _toast(summary ?? adminActionDone(call.namespace, call.action));
      await refresh(afterChange: true);
    } catch (error) {
      if (!mounted) return;
      _toast(_errorText(error), error: true);
    }
  }

  Future<dynamic> runDirectAction(
    String namespace,
    String action,
    JsonMap body,
  ) async {
    try {
      final value = await widget.dependencies.service.invokeAction(
        namespace,
        action,
        body: body,
        timeout: const Duration(minutes: 10),
      );
      if (!mounted) return value;
      const mutations = {
        'account_update',
        'account_password',
        'account_delete',
        'wallet_mint',
        'budget_set',
        'purchases_label',
        'payout_resolve',
        'approve',
        'deny',
        'publish',
        'unpublish',
        'respond',
        'llm_provider_set',
        'llm_decision_set',
        'llm_memory_set',
        'llm_image_set',
        'llm_voice_set',
        'plugins_load',
        'plugins_unload',
        'plugins_stop',
        'plugins_set_active',
        'update',
        'admin_chat_report_resolve',
        'admin_request_status',
        'partner_key_create',
        'partner_key_revoke',
        'admin_terminate_sandbox',
        'mcp_oauth_set',
      };
      if (mutations.contains(action)) {
        _toast(adminActionDone(namespace, action));
        await refresh(afterChange: true);
      }
      return value;
    } catch (error) {
      if (mounted) _toast(_errorText(error), error: true);
      rethrow;
    }
  }

  void navigateToLabel(String label) {
    for (var s = 0; s < sections.length; s++) {
      for (var p = 0; p < sections[s].pages.length; p++) {
        if (sections[s].pages[p].label == label) {
          select(s, p);
          return;
        }
      }
    }
  }

  Future<void> openSearch() async {
    final entries = <(int, int, AdminPage)>[
      for (var s = 0; s < sections.length; s++)
        for (var p = 0; p < sections[s].pages.length; p++)
          (s, p, sections[s].pages[p]),
    ];
    final picked = await showSearch<(int, int)?>(
      context: context,
      delegate: AdminSearch(entries),
    );
    if (picked != null) select(picked.$1, picked.$2);
  }

  @override
  Widget build(BuildContext context) => _shell();

  Widget _shell() => Builder(
    builder: (context) {
      final scheme = Theme.of(context).colorScheme;
      final width = MediaQuery.sizeOf(context).width;
      final compact = width < Breakpoints.expanded;
      final actions = [
        IconButton(
          tooltip: context.l10n.search2,
          onPressed: openSearch,
          icon: const Icon(AppIcons.search),
        ),
        IconButton(
          tooltip: context.l10n.refresh,
          onPressed: current.standalone ? null : refresh,
          icon: const Icon(AppIcons.refreshCw),
        ),
      ];
      final content = Column(
        children: [
          // On compact screens the app bar carries the title and actions.
          if (!compact)
            Padding(
              padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(28, 22, 20, 14)),
              child: Row(
                children: [
                  Container(
                    width: 52,
                    height: 52,
                    decoration: ShapeDecoration(
                      color: ThemeRoles.wellFill(context),
                      shape: context.style.shape(context.corner(20)),
                    ),
                    child: Icon(
                      current.selectedIcon,
                      color: ThemeRoles.selectedInk(context),
                      size: context.iconSize(26),
                    ),
                  ),
                  SizedBox(width: context.space(16)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        AdminText(
                          context.l10n.data(sections[section].label),
                          style: SectionTitle.styleOf(context),
                        ),
                        AdminText(
                          context.l10n.data(current.label),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 30,
                            height: 1.15,
                            letterSpacing: -.6,
                            fontWeight: context.weight(700),
                          ),
                        ),
                        AdminText(
                          context.l10n.data(current.hint),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: context.text.label,
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  ...actions,
                  SizedBox(width: context.space(4)),
                  IconButton.filledTonal(
                    tooltip: context.l10n.closeAdminConsole,
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(AppIcons.close),
                  ),
                ],
              ),
            )
          else
            SizedBox(height: context.space(8)),
          Expanded(
            child: AnimatedSwitcher(
              duration: context.motion(280),
              switchInCurve: Curves.easeOutCubic,
              transitionBuilder: (child, animation) => FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: Tween(
                    begin: const Offset(0, .02),
                    end: Offset.zero,
                  ).animate(animation),
                  child: child,
                ),
              ),
              child: KeyedSubtree(
                key: ValueKey(current.label),
                child: current.custom != null
                    ? current.custom!(widget.dependencies)
                    : current.providers
                    ? Padding(
                        padding: context.insets(EdgeInsets.symmetric(
                          horizontal: width < 600 ? 16 : 28,
                        )),
                        child: LlmProvidersTab(
                          service: widget.dependencies.service,
                        ),
                      )
                    : AdminPageContent(
                        key: ValueKey(current.label),
                        page: current.label,
                        results: results,
                        loading: loading,
                        onRefresh: refresh,
                        onLiveRefresh: () => refresh(background: true),
                        onAction: (namespace, action, body) =>
                            runAction(AdminCall(namespace, action, body)),
                        onDirectAction: runDirectAction,
                        onNavigate: navigateToLabel,
                        onQuery: setQuery,
                        oauthRedirectUri: McpSignIn(
                          widget.dependencies.service,
                        ).redirectUri,
                      ),
              ),
            ),
          ),
        ],
      );

      if (compact) {
        return Scaffold(
          backgroundColor: context.surfaceColor(SurfaceRole.page),
          drawer: Navigation(
            selectedSection: section,
            selectedPage: page,
            onSelect: (s, p) {
              Navigator.pop(context);
              select(s, p);
            },
          ),
          appBar: AppBar(
            toolbarHeight: kToolbarHeight,
            backgroundColor: context.surfaceColor(SurfaceRole.page),
            surfaceTintColor: Colors.transparent,
            titleSpacing: 0,
            title: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AdminText(
                  context.l10n.data(current.label),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.heading,
                    fontWeight: context.weight(700),
                    letterSpacing: -.3,
                  ),
                ),
                AdminText(
                  context.l10n.data(current.hint),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: context.text.small,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
            actions: [
              ...actions,
              IconButton(
                tooltip: context.l10n.closeAdminConsole,
                onPressed: () => Navigator.pop(context),
                icon: const Icon(AppIcons.close),
              ),
            ],
          ),
          body: content,
        );
      }
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        body: SafeArea(
          child: Row(
            children: [
              SizedBox(
                width: 288,
                child: Navigation(
                  permanent: true,
                  selectedSection: section,
                  selectedPage: page,
                  onSelect: select,
                ),
              ),
              Expanded(
                child: Padding(
                  padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(0, 10, 10, 10)),
                  child: Material(
                    color: context.surfaceColor(SurfaceRole.card),
                    clipBehavior: Clip.antiAlias,
                    shape: RoundedRectangleBorder(
                      borderRadius:
                          BorderRadius.circular(AppShape.innerOf(context)+ 4),
                      side: context.surfaceEdge(SurfaceRole.card),
                    ),
                    child: content,
                  ),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

