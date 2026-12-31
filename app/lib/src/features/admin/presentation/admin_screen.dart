import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../shared/console/console_frame.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/navigation/app_paths.dart';
import '../../tools/presentation/connect/mcp_sign_in.dart';
import '../data/admin_answers.dart';
import '../domain/admin_call.dart';
import 'admin_forms.dart';
import 'admin_page_content.dart';
import 'admin_search.dart';
import 'admin_sections.dart';
import 'llm_providers_tab.dart';

/// Complete platform administration console. Its hierarchy mirrors the web
/// console and every card talks to the backend action used by that page.
class AdminScreen extends ConsumerStatefulWidget {
  const AdminScreen({super.key, this.page = '', this.onPage});

  /// The page it shows by its name in the address; the first without one.
  final String page;

  /// The person went to another page.
  final ValueChanged<String>? onPage;

  @override
  ConsumerState<AdminScreen> createState() => _AdminScreenState();
}

class _AdminScreenState extends ConsumerState<AdminScreen> {
  late int section, page;

  /// The section and the page in it that are called so.
  static (int, int)? _find(bool Function(String label) called) => [
    for (final (s, section) in adminSections.indexed)
      for (final (p, page) in section.pages.indexed)
        if (called(page.label)) (s, p),
  ].firstOrNull;

  void _follow() => _show(_find((label) => AppPaths.slug(label) == widget.page) ?? (0, 0));

  void _show((int, int) at) {
    section = at.$1;
    page = at.$2;
  }

  @override
  void initState() {
    super.initState();
    _follow();
  }

  @override
  void didUpdateWidget(AdminScreen old) {
    super.didUpdateWidget(old);
    if (widget.page != old.page) _follow();
  }

  AdminPage get current => adminSections[section].pages[page];

  /// What reads the page on screen; null for one that reads on its own.
  NotifierProvider<AdminAnswers, AdminPageData>? get _answers =>
      current.standalone ? null : adminAnswersProvider(current.calls);

  Future<void> refresh({bool background = false, bool afterChange = false}) async {
    if (_answers case final answers?) {
      await ref.read(answers.notifier).refresh(background: background, afterChange: afterChange);
    }
  }

  void select(int nextSection, int nextPage) {
    setState(() => _show((nextSection, nextPage)));
    widget.onPage?.call(AppPaths.slug(current.label));
  }

  static int _importCount(Object? value, String key) {
    final v = value is Map ? value[key] : null;
    return v is num ? v.toInt() : 0;
  }

  /// Why the first agent of an import was not added, null when all were.
  static String? _importFailure(dynamic value) {
    for (final row in asJsonMaps(asJsonMap(value)['results'])) {
      final error = '${row['error'] ?? ''}'.trim();
      if (row['status'] == 'failed' && error.isNotEmpty) return error;
    }
    return null;
  }

  Future<void> runAction(AdminCall call) async {
    final body = await showAdminActionForm(
      context,
      namespace: call.namespace,
      action: call.action,
      initialBody: call.body,
    );
    if (body == null || !mounted) return;
    try {
      var value = await ref
          .read(tootiServiceProvider)
          .invokeAction(call.namespace, call.action, body: body, timeout: const Duration(minutes: 10));
      String? summary;
      if (call.namespace == 'bots' && call.action == 'agent_import_samples') {
        // One call imports for a bounded time; carry on until nothing is left.
        var added = _importCount(value, 'added');
        var failed = _importCount(value, 'failed');
        var remaining = _importCount(value, 'remaining');
        var reason = _importFailure(value);
        for (var round = 0; round < 40 && remaining > 0 && mounted; round++) {
          final before = added;
          value = await ref
              .read(tootiServiceProvider)
              .invokeAction(call.namespace, call.action, body: body, timeout: const Duration(minutes: 10));
          added += _importCount(value, 'added');
          failed += _importCount(value, 'failed');
          reason ??= _importFailure(value);
          remaining = _importCount(value, 'remaining');
          if (added == before) break;
        }
        summary =
            'Added $added agent${added == 1 ? '' : 's'}'
            '${failed > 0 ? ', $failed failed${reason == null ? '' : ' ($reason)'}' : ''}'
            '${remaining > 0 ? ', $remaining left (run import again)' : ''}';
      }
      if (!mounted) return;
      ref.read(_answers!.notifier).show(call.label, value);
      tell(summary ?? adminActionDone(call.namespace, call.action));
      await refresh(afterChange: true);
    } catch (error) {
      tell(errorText(error));
    }
  }

  Future<dynamic> runDirectAction(String namespace, String action, Map<String, dynamic> body) async {
    try {
      final value = await ref
          .read(tootiServiceProvider)
          .invokeAction(namespace, action, body: body, timeout: const Duration(minutes: 10));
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
        tell(adminActionDone(namespace, action));
        await refresh(afterChange: true);
      }
      return value;
    } catch (error) {
      tell(errorText(error));
      rethrow;
    }
  }

  void navigateToLabel(String label) {
    if (_find((name) => name == label) case (final s, final p)) select(s, p);
  }

  Future<void> openSearch() async {
    final entries = <(int, int, AdminPage)>[
      for (var s = 0; s < adminSections.length; s++)
        for (var p = 0; p < adminSections[s].pages.length; p++) (s, p, adminSections[s].pages[p]),
    ];
    final picked = await showSearch<(int, int)?>(context: context, delegate: AdminSearch(entries));
    if (picked != null) select(picked.$1, picked.$2);
  }

  @override
  Widget build(BuildContext context) => _shell();

  Widget _shell() => Builder(
    builder: (context) {
      final data = _answers == null ? const AdminPageData() : ref.watch(_answers!);
      final width = MediaQuery.sizeOf(context).width;
      final compact = width < Breakpoints.expanded;
      final actions = [
        IconButton(tooltip: context.l10n.search2, onPressed: openSearch, icon: const Icon(AppIcons.search)),
        // On a phone the pages are pulled to read them again.
        if (!compact)
          IconButton(
            tooltip: context.l10n.refresh,
            onPressed: current.standalone ? null : refresh,
            icon: const Icon(AppIcons.refreshCw),
          ),
      ];
      return ConsoleFrame(
        name: context.l10n.adminConsole,
        groups: [
          for (final s in adminSections)
            (label: s.label, pages: [for (final p in s.pages) (label: p.label, icon: p.icon)]),
        ],
        selected: (section, page),
        onSelect: select,
        title: context.l10n.data(current.label),
        hint: context.l10n.data(current.hint),
        closeLabel: context.l10n.closeAdminConsole,
        onClose: () => Navigator.pop(context),
        actions: actions,
        child: AnimatedSwitcher(
          duration: context.motion(280),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(begin: const Offset(0, .02), end: Offset.zero).animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(current.label),
            child: current.custom != null
                ? current.custom!()
                : current.providers
                ? Padding(
                    padding: context.insets(EdgeInsets.symmetric(horizontal: width < 600 ? 16 : 28)),
                    child: const LlmProvidersTab(),
                  )
                : AdminPageContent(
                    key: ValueKey(current.label),
                    page: current.label,
                    results: data.results,
                    loading: data.loading,
                    onRefresh: refresh,
                    onLiveRefresh: () => refresh(background: true),
                    onAction: (namespace, action, body) => runAction(AdminCall(namespace, action, body)),
                    onDirectAction: runDirectAction,
                    onNavigate: navigateToLabel,
                    onQuery: ref.read(_answers!.notifier).ask,
                    oauthRedirectUri: McpSignIn(ref.read(tootiServiceProvider)).redirectUri,
                  ),
          ),
        ),
      );
    },
  );
}
