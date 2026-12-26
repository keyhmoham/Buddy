import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/skeleton.dart';
import 'admin_ai_pages.dart';
import 'admin_cards.dart';
import 'admin_catalog_pages.dart';
import 'admin_developer_pages.dart';
import 'admin_editors.dart';
import 'admin_finance_pages.dart';
import 'admin_format.dart';
import 'admin_health_page.dart';
import 'admin_machine_editor.dart';
import 'admin_model_editors.dart';
import 'admin_ops_pages.dart';
import 'admin_people_pages.dart';
import 'admin_prompt_editor.dart';
import 'admin_reports_pages.dart';
import 'admin_storage_pages.dart';
import 'admin_talent_pages.dart';
import 'admin_widgets.dart';

typedef AdminAction =
    Future<void> Function(
      String namespace,
      String action,
      Map<String, dynamic> initialBody,
    );
typedef AdminDirectAction =
    Future<dynamic> Function(
      String namespace,
      String action,
      Map<String, dynamic> body,
    );

/// Purpose-built content for every route in the admin console. The page name
/// maps one-to-one to the original Expo route; only the surrounding shell is
/// shared.
class AdminPageContent extends StatefulWidget {
  const AdminPageContent({
    super.key,
    required this.page,
    required this.results,
    required this.loading,
    required this.onRefresh,
    this.onLiveRefresh,
    required this.onAction,
    required this.onDirectAction,
    required this.onNavigate,
    this.onQuery,
    this.oauthRedirectUri = '',
  });

  final String page;
  final Map<String, dynamic> results;
  final bool loading;
  final Future<void> Function() onRefresh;

  /// Periodic refresh used by live pages. It must update the data in place;
  /// falls back to [onRefresh] when not given.
  final Future<void> Function()? onLiveRefresh;
  final AdminAction onAction;
  final AdminDirectAction onDirectAction;
  final ValueChanged<String> onNavigate;

  /// Re-requests one call of the page with extra request fields, e.g. the
  /// period of the finance overview.
  final Future<void> Function(String call, Map<String, dynamic> body)? onQuery;

  /// Where providers send people back after signing in to an MCP server: the
  /// redirect an OAuth client for one has to be created with.
  final String oauthRedirectUri;

  @override
  State<AdminPageContent> createState() => AdminPageContentState();
}

class AdminPageContentState extends State<AdminPageContent> {
  /// A change one of the pages makes to what this one holds.
  void update(VoidCallback change) => setState(change);

  final search = TextEditingController();

  /// A provider picked on a model picker that offers no model for it yet:
  /// shown, but not saved (the node takes a provider only with a model).
  final Map<String, String> pickedProvider = {};
  String filter = 'all';

  /// Which chat reports are listed (the page starts with the open ones).
  String reportStatus = 'open';
  String postReportStatus = 'open';
  String sort = 'created';
  bool ascending = false;
  bool live = true;
  bool advanced = false;
  final selected = <String>{};
  final cpu = <double>[];
  final memory = <double>[];
  Timer? timer;
  bool ticking = false;

  @override
  void initState() {
    super.initState();
    _configureTimer();
    _sampleNode();
  }

  @override
  void didUpdateWidget(covariant AdminPageContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.page != widget.page) {
      search.clear();
      filter = 'all';
      sort = 'created';
      ascending = false;
      selected.clear();
      live = true;
      _configureTimer();
    }
    // Seed the charts with the first reading; afterwards they advance once
    // per live tick so partial updates of other panels do not add samples.
    if (cpu.isEmpty &&
        !identical(
          oldWidget.results['admin.node_stats'],
          widget.results['admin.node_stats'],
        )) {
      _sampleNode();
    }
  }

  void _configureTimer() {
    timer?.cancel();
    if (widget.page == 'Node · Host' || widget.page == 'Node · Logs') {
      timer = Timer.periodic(
        Duration(seconds: widget.page == 'Node · Logs' ? 3 : 5),
        (_) async {
          if (!mounted || !live || widget.loading || ticking) return;
          ticking = true;
          final page = widget.page;
          try {
            await (widget.onLiveRefresh ?? widget.onRefresh)();
          } finally {
            ticking = false;
          }
          if (mounted && page == widget.page) setState(_sampleNode);
        },
      );
    }
  }

  void _sampleNode() {
    if (widget.page != 'Node · Host') return;
    final resources = asJsonMap(
      asJsonMap(widget.results['admin.node_stats'])['resources'],
    );
    if (resources.isEmpty) return;
    final cores = asJsonNum(resources['cpu_cores'], fallback: 1);
    final load = doubleList(resources['load_avg']);
    cpu.add(
      ((load.isEmpty ? 0 : load.first) / (cores == 0 ? 1 : cores) * 100).clamp(
        0,
        100,
      ),
    );
    memory.add(asJsonNum(resources['mem_used_percent']).clamp(0, 100));
    if (cpu.length > 60) cpu.removeAt(0);
    if (memory.length > 60) memory.removeAt(0);
  }

  @override
  void dispose() {
    timer?.cancel();
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.loading && widget.results.isEmpty) {
      return const SkeletonPage();
    }
    final errors = widget.results.entries
        .where((entry) => asJsonMap(entry.value).containsKey('error'))
        .toList();
    final gutter = MediaQuery.sizeOf(context).width < 600 ? 16.0 : 28.0;
    return RefreshIndicator(
      onRefresh: widget.onRefresh,
      child: ListView(
        key: PageStorageKey(widget.page),
        padding: EdgeInsets.fromLTRB(gutter, context.space(8), gutter, context.space(48)),
        children: [
          if (errors.isNotEmpty)
            Container(
              margin: context.insets(const EdgeInsets.only(bottom: 16)),
              padding: context.insets(const EdgeInsets.all(16)),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.errorContainer,
                borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    AppIcons.cloudOff,
                    color: Theme.of(context).colorScheme.onErrorContainer,
                  ),
                  SizedBox(width: context.space(12)),
                  Expanded(
                    child: AdminText(
                      errors
                          .map((e) => '${e.key}: ${asJsonMap(e.value)['error']}')
                          .join('\n'),
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.onErrorContainer,
                        fontSize: context.text.label,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          _page(),
        ],
      ),
    );
  }

  Widget _page() => switch (widget.page) {
    'Overview' => _overview(),
    'Users' => _users(),
    'Projects' => _projects(),
    'Chat reports' => _chatReports(),
    'Post reports' => _postReports(),
    'Agents' => _agents(),
    'Apps' => _apps(),
    'Talent' => _talent(),
    'Talent requests' => _talentRequests(),
    'Finance · Overview' => _finance(),
    'Finance · Purchases' => _purchases(),
    'Finance · Payouts' => _payouts(),
    'Developer API' => _developer(),
    'Models' => _models(),
    'Decision model' => _decision(),
    'Image model' => _imageModel(),
    'Voice' => _voice(),
    'Memory models' => _memoryModels(),
    'Health' => _health(),
    'Node · Host' => _node(),
    'Node · Modules' => _nodePlugins(),
    'Node · Logs' => _logs(),
    'Sandboxes' => _sandboxes(),
    'Storage' => _storage(),
    'Settings · Pricing' => _pricing(),
    'Settings · Machine' => _machine(),
    'Settings · Agentic engine' => _agenticEngine(),
    'Settings · Agent instructions' => _agentInstructions(),
    'Settings · Categories' => _categories(),
    _ => AdminEmptyState(
      context.l10n.pageUnavailable,
      context.l10n.thisAdminRouteHasNoVisual,
    ),
  };

  Widget _overview() => buildOverviewPage(this);

  Widget _users() => buildUsersPage(this);

  void editUser(Map<String, dynamic> a) => buildEditUser(this, a);

  Widget _projects() => buildProjectsPage(this);

  Widget _agents() => buildAgentsPage(this);

  List<Widget> agentRow(
    Map<String, dynamic> b,
    Map<String, dynamic>? listing,
  ) =>
      buildAgentRow(this, b, listing);

  Widget _apps() => buildAppsPage(this);

  Widget appSection(
    String title,
    List<Map<String, dynamic>> rows,
    List<Map<String, dynamic>> listings,
    bool Function(Map<String, dynamic>) isServer,
  ) =>
      buildAppSection(this, title, rows, listings, isServer);

  /// The OAuth client people sign in to an MCP server with, for providers
  /// that will not register Buddy by themselves. Its secret is never shown;
  /// leaving it empty keeps the saved one.
  Future<void> mcpClient(Map<String, dynamic> server, String name) async => buildMcpClient(this, server, name);

  Widget _talent() => buildTalentPage(this);

  void setPeriod(String value) => buildSetPeriod(this, value);

  /// Requests for talent people posted, which partners read through their
  /// API key, and the partner keys themselves.
  Widget _talentRequests() => buildTalentRequestsPage(this);

  Future<void> createPartnerKey() async => buildCreatePartnerKey(this);

  Future<void> revokePartnerKey(Map<String, dynamic> key) async => buildRevokePartnerKey(this, key);

  /// The developer API across every organization: what each spent and called
  /// in the last days, and the latest requests (read-only).
  Widget _developer() => buildDeveloperPage(this);

  /// Platforms and the boolean bridge onto main Buddy.
  Widget developerPlatforms() => buildDeveloperPlatformsPage(this);

  Widget developerLogs(
    List<Map<String, dynamic>> logs, {
    bool withOrg = false,
  }) =>
      buildDeveloperLogs(this, logs, withOrg: withOrg);

  Future<void> showDeveloperOrg(Map<String, dynamic> org) async => buildShowDeveloperOrg(this, org);

  Widget _finance() => buildFinancePage(this);

  Widget _purchases() => buildPurchasesPage(this);

  Future<void> labelPurchases(
    List<Map<String, dynamic>> purchases,
    bool sandbox,
  ) async =>
      buildLabelPurchases(this, purchases, sandbox);

  Widget _payouts() => buildPayoutsPage(this);

  void resolvePayout(Map<String, dynamic> p, String status) => buildResolvePayout(this, p, status);

  Widget _models() => buildModelsPage(this);

  /// Disabling hides a model from new agents, the pickers and the developer
  /// API; agents already on it keep running. The provider is saved whole.
  Future<void> setModelDisabled(Map<String, dynamic> model, bool disabled) => buildSetModelDisabled(this, model, disabled);

  /// Brings Vercel AI Gateway's catalog into a Vercel provider at Vercel's
  /// price plus a markup; importing again updates the models in place.
  Future<void> importVercel(List<Map<String, dynamic>> vercel) async => buildImportVercel(this, vercel);

  Future<void> showModel(
    List<Map<String, dynamic>> providers, {
    Map<String, dynamic>? provider,
    Map<String, dynamic>? model,
  }) async =>
      buildShowModel(this, providers, provider: provider, model: model);

  Future<void> removeModel(Map<String, dynamic> model) async => buildRemoveModel(this, model);

  Widget _decision() => buildDecisionPage(this);

  /// The node's image model: agents make images with their image tool using
  /// this one model, whatever model they run on, charged at its prices.
  Widget _imageModel() => buildImageModelPage(this);

  /// Live voice chat models (Admin → AI → Voice): transcription hears the
  /// person, speech speaks Buddy's reply. Mark models Speech / Transcription
  /// (or Live) on the Models page so they appear here.
  Widget _voice() => buildVoicePage(this);

  Widget voiceRoleCard({
    required String role,
    required String title,
    required IconData icon,
    required String subtitle,
    required Map<String, dynamic> roles,
    required List<Map<String, dynamic>> providers,
    required bool showVoiceName,
  }) =>
      buildVoiceRoleCard(this, role: role, title: title, icon: icon, subtitle: subtitle, roles: roles, providers: providers, showVoiceName: showVoiceName);

  /// Provider then model, each picked with chips. The node takes a provider
  /// only with one of its models, so picking a provider picks its first
  /// model too and saves both; a provider with no model for this purpose is
  /// shown with a hint and not saved. Options the node no longer offers stay
  /// visible (marked unavailable) so the current choice shows.
  Widget modelPicker({
    required String slot,
    required List<Map<String, dynamic>> providers,
    required String providerId,
    required String modelId,
    required List<Map<String, dynamic>> Function(String providerId) modelsOf,
    required void Function(String providerId, String modelId) onSelect,
    bool allowNone = false,
  }) =>
      buildModelPicker(this, slot: slot, providers: providers, providerId: providerId, modelId: modelId, modelsOf: modelsOf, onSelect: onSelect, allowNone: allowNone);

  Widget _memoryModels() => buildMemoryModelsPage(this);

  Widget memorySlot({
    required String title,
    required IconData icon,
    required String hint,
    required List<Map<String, dynamic>> providers,
    required Map<String, dynamic> setting,
    required String providerKey,
    required String modelKey,
    required String listKey,
    dynamic active,
    bool confirm = false,
  }) =>
      buildMemorySlot(this, title: title, icon: icon, hint: hint, providers: providers, setting: setting, providerKey: providerKey, modelKey: modelKey, listKey: listKey, active: active, confirm: confirm);

  Future<bool> showConfirm(String title, String message, String action) async =>
      await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(AppIcons.circleQuestionMark),
          title: AdminText(title),
          content: AdminText(message),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: AdminText(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: AdminText(action),
            ),
          ],
        ),
      ) ==
      true;

  Widget _health() => buildHealthPage(this);

  Widget liveChip(String period) => buildLiveChip(this, period);

  Widget _node() => buildNodePage(this);

  Widget _nodePlugins() => buildNodePluginsPage(this);

  Widget _logs() => buildLogsPage(this);

  Widget _sandboxes() => buildSandboxesPage(this);

  Future<void> terminateSandbox(Map<String, dynamic> row) async => buildTerminateSandbox(this, row);

  Widget _chatReports() => buildChatReportsPage(this);

  Widget _postReports() => buildPostReportsPage(this);

  Widget _storage() => buildStoragePage(this);

  Widget _pricing() => PricingEditor(
    key: ValueKey(jsonEncode(asJsonMap(widget.results['settings.get'])['pricing'])),
    settings: asJsonMap(widget.results['settings.get']),
    onSave: (pricing) =>
        widget.onDirectAction('settings', 'update', {'pricing': pricing}),
    onModels: () => widget.onNavigate(context.l10n.models),
  );

  Widget _machine() => MachineEditor(
    key: ValueKey(jsonEncode(asJsonMap(widget.results['settings.get'])['machine'])),
    settings: asJsonMap(widget.results['settings.get']),
    onSave: (machine) =>
        widget.onDirectAction('settings', 'update', {'machine': machine}),
  );

  /// The engine the node's agents run on (settings.agentic_engine): deep
  /// agents (the default) or DeepSeek Harness. Agents move on their next turn.
  Widget _agenticEngine() {
    final current =
        '${asJsonMap(widget.results['settings.get'])['agentic_engine'] ?? 'deepagents'}';
    const engines = {'deepagents': 'Deep agents', 'harness': 'DeepSeek Harness'};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminText(
          context.l10n.whatEveryAgentOnThisNode,
        ),
        SizedBox(height: context.space(16)),
        Wrap(
          spacing: context.space(8),
          runSpacing: context.space(8),
          children: [
            for (final e in engines.entries)
              ChoiceChip(
                label: AdminText(e.value),
                selected: e.key == current,
                onSelected: (_) {
                  if (e.key != current) {
                    widget.onDirectAction('settings', 'update', {'agentic_engine': e.key});
                  }
                },
              ),
          ],
        ),
      ],
    );
  }

  Widget _agentInstructions() => PromptEditor(
    key: ValueKey(
      asJsonMap(widget.results['settings.get'])['universal_system_prompt'],
    ),
    value:
        '${asJsonMap(widget.results['settings.get'])['universal_system_prompt'] ?? ''}',
    onSave: (value) => widget.onDirectAction('settings', 'update', {
      'universal_system_prompt': value,
    }),
  );

  Widget _categories() => buildCategoriesPage(this);

  Future<void> addCategory(List<String> enabled) async => buildAddCategory(this, enabled);

  void showProject(Map<String, dynamic> project) => buildShowProject(this, project);

  void showUser(Map<String, dynamic> account, {int tab = 0}) => buildShowUser(this, account, tab: tab);

  Widget heading(String text) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(4, 0, 4, 12)),
    child: AdminText(
      text,
      style: TextStyle(
        fontSize: context.text.heading,
        letterSpacing: -.2,
        fontWeight: context.weight(700),
      ),
    ),
  );

  Widget personCell(
    String name,
    String secondary, {
    IconData? icon,
    String avatar = '',
  }) => Row(
    children: [
      AdminAvatar(name, size: 34, icon: icon, avatar: avatar),
      SizedBox(width: context.space(10)),
      Expanded(child: primaryCell(name, secondary)),
    ],
  );

  /// A toolbar whose [actions] sit beside [main] on wide screens and wrap
  /// below it on narrow ones, so neither side gets squeezed.
  Widget toolbar(Widget main, List<Widget> actions) => LayoutBuilder(
    builder: (context, constraints) {
      if (constraints.maxWidth >= 640) {
        return Row(
          children: [
            Expanded(child: main),
            for (final action in actions) ...[SizedBox(width: context.space(8)), action],
          ],
        );
      }
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          main,
          SizedBox(height: context.space(10)),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            alignment: WrapAlignment.end,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: actions,
          ),
        ],
      );
    },
  );

  /// A list row whose actions trail on wide screens and move under the text
  /// on narrow ones, so the title keeps its width.
  Widget adaptiveTile({
    Widget? leading,
    required Widget title,
    Widget? subtitle,
    required List<Widget> actions,
    EdgeInsetsGeometry? contentPadding,
  }) => LayoutBuilder(
    builder: (context, constraints) {
      final buttons = Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        spacing: context.space(4),
        runSpacing: context.space(4),
        children: actions,
      );
      final wide = constraints.maxWidth >= 560;
      return ListTile(
        contentPadding: contentPadding,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
        ),
        leading: leading,
        title: title,
        subtitle: wide || actions.isEmpty
            ? subtitle
            : Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (subtitle != null) subtitle,
                  SizedBox(height: context.space(6)),
                  buttons,
                ],
              ),
        trailing: wide && actions.isNotEmpty ? buttons : null,
      );
    },
  );

  Widget settingStatus(Map<String, dynamic> setting) => buildSettingStatus(this, setting);

  Map<String, dynamic> decisionBody(
    Map<String, dynamic> setting, {
    bool? enabled,
    String? provider,
    String? model,
  }) =>
      buildDecisionBody(this, setting, enabled: enabled, provider: provider, model: model);

  Map<String, dynamic> memoryBody(Map<String, dynamic> setting) => buildMemoryBody(this, setting);

  List<Map<String, dynamic>> decisionModels(
    List<Map<String, dynamic>> providers,
    String providerId,
  ) =>
      buildDecisionModels(this, providers, providerId);

  TextStyle muted() => TextStyle(
    color: Theme.of(context).colorScheme.onSurfaceVariant,
    fontSize: context.text.small,
    height: 1.35,
  );
}

