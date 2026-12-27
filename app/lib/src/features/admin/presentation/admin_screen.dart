import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../tools/presentation/connect/mcp_sign_in.dart';
import '../data/admin_answers.dart';
import '../domain/admin_call.dart';
import 'admin_forms.dart';
import 'admin_navigation.dart';
import 'admin_page_content.dart';
import 'admin_sections.dart';
import 'admin_widgets.dart';
import 'llm_providers_tab.dart';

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
    setState(() {
      section = nextSection;
      page = nextPage;
    });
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
      ref.read(_answers!.notifier).show(call.label, value);
      tell(summary ?? adminActionDone(call.namespace, call.action));
      await refresh(afterChange: true);
    } catch (error) {
      tell(_errorText(error));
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
        tell(adminActionDone(namespace, action));
        await refresh(afterChange: true);
      }
      return value;
    } catch (error) {
      tell(_errorText(error));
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
      final data = _answers == null ? const AdminPageData() : ref.watch(_answers!);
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
                        child: const LlmProvidersTab(),
                      )
                    : AdminPageContent(
                        key: ValueKey(current.label),
                        page: current.label,
                        results: data.results,
                        loading: data.loading,
                        onRefresh: refresh,
                        onLiveRefresh: () => refresh(background: true),
                        onAction: (namespace, action, body) =>
                            runAction(AdminCall(namespace, action, body)),
                        onDirectAction: runDirectAction,
                        onNavigate: navigateToLabel,
                        onQuery: ref.read(_answers!.notifier).ask,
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

