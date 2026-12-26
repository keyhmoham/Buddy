import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import 'admin_ai_pages.dart';
import 'admin_catalog_pages.dart';
import 'admin_developer_pages.dart';
import 'admin_finance_pages.dart';
import 'admin_health_page.dart';
import 'admin_ops_pages.dart';
import 'admin_people_pages.dart';
import 'admin_reports_pages.dart';
import 'admin_storage_pages.dart';
import 'admin_talent_pages.dart';
import 'admin_widgets.dart';

import 'admin_page_host.dart';
import 'admin_settings_pages.dart';
import 'admin_calls.dart';
import 'admin_voice_page.dart';

/// Purpose-built content for every route in the admin console. The page name
/// maps one-to-one to the original Expo route; only the surrounding shell is
/// shared.
class AdminPageContent extends StatelessWidget {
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
  Widget build(BuildContext context) => AdminPageHost(
    name: page,
    page: _draw,
    results: results,
    loading: loading,
    onRefresh: onRefresh,
    onLiveRefresh: onLiveRefresh,
    onAction: onAction,
    onDirectAction: onDirectAction,
    onNavigate: onNavigate,
    onQuery: onQuery,
    oauthRedirectUri: oauthRedirectUri,
  );

  Widget _draw(AdminPageHostState host) => switch (page) {
    'Overview' => overviewPage(host),
    'Users' => usersPage(host),
    'Projects' => projectsPage(host),
    'Chat reports' => chatReportsPage(host),
    'Post reports' => postReportsPage(host),
    'Agents' => agentsPage(host),
    'Apps' => appsPage(host),
    'Talent' => talentPage(host),
    'Talent requests' => talentRequestsPage(host),
    'Finance · Overview' => financePage(host),
    'Finance · Purchases' => purchasesPage(host),
    'Finance · Payouts' => payoutsPage(host),
    'Developer API' => developerPage(host),
    'Models' => modelsPage(host),
    'Decision model' => decisionPage(host),
    'Image model' => imageModelPage(host),
    'Voice' => voicePage(host),
    'Memory models' => memoryModelsPage(host),
    'Health' => healthPage(host),
    'Node · Host' => nodePage(host),
    'Node · Modules' => nodePluginsPage(host),
    'Node · Logs' => logsPage(host),
    'Sandboxes' => sandboxesPage(host),
    'Storage' => storagePage(host),
    'Settings · Pricing' => pricingPage(host),
    'Settings · Machine' => machinePage(host),
    'Settings · Agentic engine' => agenticEnginePage(host),
    'Settings · Agent instructions' => agentInstructionsPage(host),
    'Settings · Categories' => categoriesPage(host),
    _ => AdminEmptyState(
      host.context.l10n.pageUnavailable,
      host.context.l10n.thisAdminRouteHasNoVisual,
    ),
  };
}
