import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../tools/presentation/connect/mcp_sign_in.dart';
import 'admin_forms.dart';
import 'admin_navigation.dart';
import 'admin_page_content.dart';
import 'admin_sections.dart';
import 'admin_widgets.dart';
import 'llm_providers_tab.dart';
import '../../../data/providers.dart';

/// Complete platform administration console. Its hierarchy mirrors the web
/// console and every card talks to the backend action used by that page.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key});

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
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

  AdminPage get current => adminSections[section].pages[page];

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
          value = await ref.read(buddyServiceProvider).invokeAction(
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
          ref.read(buddyServiceProvider).invokeAction(
            namespace,
            action,
            body: body,
            timeout: const Duration(minutes: 1),
          ),
    );
    if (body == null || !mounted) return;
    try {
      var value = await ref.read(buddyServiceProvider).invokeAction(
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
          value = await ref.read(buddyServiceProvider).invokeAction(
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
    Map<String, dynamic> body,
  ) async {
    try {
      final value = await ref.read(buddyServiceProvider).invokeAction(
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
    for (var s = 0; s < adminSections.length; s++) {
      for (var p = 0; p < adminSections[s].pages.length; p++) {
        if (adminSections[s].pages[p].label == label) {
          select(s, p);
          return;
        }
      }
    }
  }

  Future<void> openSearch() async {
    final entries = <(int, int, AdminPage)>[
      for (var s = 0; s < adminSections.length; s++)
        for (var p = 0; p < adminSections[s].pages.length; p++)
          (s, p, adminSections[s].pages[p]),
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
                          context.l10n.data(adminSections[section].label),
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
                    ? current.custom!()
                    : current.providers
                    ? Padding(
                        padding: context.insets(EdgeInsets.symmetric(
                          horizontal: width < 600 ? 16 : 28,
                        )),
                        child: LlmProvidersTab(
                          service: ref.read(buddyServiceProvider),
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
                          ref.read(buddyServiceProvider),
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
                    shape: context.style.shape(AppShape.innerOf(context)+ 4, side: context.surfaceEdge(SurfaceRole.card)),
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

