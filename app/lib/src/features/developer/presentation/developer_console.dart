import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import 'developer_computers.dart';
import 'developer_format.dart';
import 'developer_keys.dart';
import 'developer_pages.dart';
import 'developer_parts.dart';
import 'developer_platform.dart';
import 'developer_playground.dart';
import 'developer_workflows.dart';

/// The developer console: the person's organizations and, for the one
/// picked, its API keys, usage, request logs, models, team, computers,
/// storage and a playground. It talks to the `developer` namespace signed in
/// as the person; the API itself is called with the keys made here.
class DeveloperConsole extends StatefulWidget {
  const DeveloperConsole({super.key, required this.service});
  final BuddyService service;

  @override
  State<DeveloperConsole> createState() => _DeveloperConsoleState();
}

class _DevPage {
  const _DevPage(this.label, this.hint, this.icon, this.selectedIcon);
  final String label;
  final String hint;
  final IconData icon;
  final IconData selectedIcon;
}

class _DevSection {
  const _DevSection(this.label, this.pages);
  final String label;
  final List<_DevPage> pages;
}

class _DeveloperConsoleState extends State<DeveloperConsole> {
  static const _sections = [
    _DevSection('Workspace', [
      _DevPage('Overview', 'Balance, caps and how to call the API',
          AppIcons.layoutDashboard, AppIcons.layoutDashboard),
      _DevPage('API keys', 'Secrets that call the developer host',
          AppIcons.keyRound, AppIcons.keyRound),
      _DevPage('Team', 'People in this organization', AppIcons.people,
          AppIcons.people),
    ]),
    _DevSection('Metering', [
      _DevPage('Usage', 'Spend and volume over time',
          AppIcons.chartLine, AppIcons.chartLine),
      _DevPage('Logs', 'Recent requests for this organization',
          AppIcons.receiptText, AppIcons.receiptText),
    ]),
    _DevSection('Models', [
      _DevPage('Catalog', 'Models this node offers', AppIcons.brain,
          AppIcons.brain),
      _DevPage('Playground', 'Try a model against this organization',
          AppIcons.flaskConical, AppIcons.flaskConical),
    ]),
    _DevSection('Compute', [
      _DevPage('Computers', 'Linux machines driven through the API',
          AppIcons.monitor, AppIcons.monitor),
      _DevPage('Storage', 'Files uploaded through the API',
          AppIcons.cloud, AppIcons.cloud),
    ]),
    _DevSection('Build', [
      _DevPage(
          'Platforms',
          'Your isolated product environments and their users',
          AppIcons.layers,
          AppIcons.layers),
      _DevPage(
          'Platform API',
          'Every non-admin action for a full Buddy client',
          AppIcons.hub,
          AppIcons.hub),
      _DevPage(
          'Workflows',
          'Install a whole product from one JSON document',
          AppIcons.network,
          AppIcons.network),
    ]),
  ];

  List<Json> _orgs = const [];
  List<Json> _invites = const [];
  String _org = 'personal';
  bool _loading = true;
  String? _error;
  int _section = 0;
  int _page = 0;

  @override
  void initState() {
    super.initState();
    _loadOrgs();
  }

  void _select(int section, int page) {
    setState(() {
      _section = section;
      _page = page;
    });
  }

  _DevPage get _currentPage => _sections[_section].pages[_page];

  Future<void> _loadOrgs() async {
    try {
      final r = await widget.service.developer('orgs_list');
      if (!mounted) return;
      setState(() {
        _orgs = asJsonMaps(r['orgs']);
        _invites = asJsonMaps(r['invites']);
        if (!_orgs.any((o) => '${o['id']}' == _org)) _org = 'personal';
        _loading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = '$e';
        });
      }
    }
  }

  Json get _current =>
      _orgs.firstWhere((o) => '${o['id']}' == _org, orElse: () => const {});

  Future<void> _createOrg() async {
    final name = await ask(context, context.l10n.newOrganization, context.l10n.name,
        hint: context.l10n.acmeLabs, action: context.l10n.create);
    if (name == null || name.trim().isEmpty) return;
    try {
      final r = await widget.service
          .developer('org_create', {'name': name.trim()});
      _org = '${asJsonMap(r['org'])['id']}';
      await _loadOrgs();
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  Future<void> _respond(Json invite, bool accept) async {
    try {
      await widget.service.developer(
          'invite_respond', {'org': invite['org'], 'accept': accept});
      await _loadOrgs();
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
  }

  Widget _pageBody(String org, bool personal) {
    final role = '${_current['role'] ?? 'owner'}';
    return switch (('$_section', '$_page')) {
      ('0', '0') => DeveloperOverview(
          key: ValueKey('overview$org'),
          service: widget.service,
          org: org,
          personal: personal,
          role: role,
          onOrgsChanged: _loadOrgs),
      ('0', '1') =>
        Keys(key: ValueKey('keys$org'), service: widget.service, org: org),
      ('0', '2') => Team(
          key: ValueKey('team$org'),
          service: widget.service,
          org: org,
          personal: personal),
      ('1', '0') =>
        Usage(key: ValueKey('usage$org'), service: widget.service, org: org),
      ('1', '1') =>
        Logs(key: ValueKey('logs$org'), service: widget.service, org: org),
      ('2', '0') => Models(service: widget.service),
      ('2', '1') => Playground(
          key: ValueKey('play$org'), service: widget.service, org: org),
      ('3', '0') => Computers(
          key: ValueKey('computers$org'), service: widget.service, org: org),
      ('3', '1') => Storage(
          key: ValueKey('storage$org'), service: widget.service, org: org),
      ('4', '0') => Platforms(
          key: ValueKey('platforms$org'),
          service: widget.service,
          org: org),
      ('4', '1') => Platform(service: widget.service),
      ('4', '2') => Workflows(
          key: ValueKey('workflows$org'), service: widget.service, org: org),
      _ => const SizedBox.shrink(),
    };
  }

  Widget _orgPicker() {
    if (_orgs.isEmpty) return const SizedBox.shrink();
    return DropdownButtonHideUnderline(
      child: DropdownButton<String>(
        value: _org,
        borderRadius: BorderRadius.circular(AppShape.controlOf(context)),
        onChanged: (v) {
          if (v == '+') {
            _createOrg();
          } else if (v != null) {
            setState(() => _org = v);
          }
        },
        items: [
          for (final o in _orgs)
            DropdownMenuItem(value: '${o['id']}', child: Text('${o['name']}')),
          DropdownMenuItem(
              value: '+', child: Text(context.l10n.newOrganization2)),
        ],
      ),
    );
  }

  Widget _invitesBanner(ColorScheme scheme) {
    if (_invites.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(
          AppSpacing.md, AppSpacing.sm, AppSpacing.md, 0)),
      child: Column(
        children: [
          for (final invite in _invites)
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.sm)),
              child: SoftCard(
                wash: true,
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        context.l10n.invitedYouToAs("${invite['invitedBy']}", "${invite['name']}", "${invite['role']}"),
                        style: TextStyle(
                            fontSize: context.text.label, color: scheme.onSurface),
                      ),
                    ),
                    TextButton(
                        onPressed: () => _respond(invite, false),
                        child: Text(context.l10n.decline)),
                    SizedBox(width: context.space(AppSpacing.xs)),
                    FilledButton(
                        onPressed: () => _respond(invite, true),
                        child: Text(context.l10n.join)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final org = _org;
    final personal = org == 'personal';
    final scheme = Theme.of(context).colorScheme;
    final wide = MediaQuery.sizeOf(context).width >= 980;
    final page = _currentPage;
    final body = _loading
        ? const SkeletonPage()
        : _error != null
            ? Center(
                child: Padding(
                    padding: context.insets(const EdgeInsets.all(AppSpacing.xl)),
                    child: Text(context.l10n.couldNotLoad3('$_error'),
                        textAlign: TextAlign.center)))
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _invitesBanner(scheme),
                  Expanded(child: _pageBody(org, personal)),
                ],
              );

    Widget contentChrome(Widget child) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(
                AppSpacing.md, AppSpacing.md, AppSpacing.md, AppSpacing.sm)),
            child: SkySectionHeader(
              icon: page.selectedIcon,
              title: context.l10n.data(page.label),
              subtitle: context.l10n.data(page.hint),
              dense: wide,
              actions: [
                _orgPicker(),
                if (Navigator.of(context).canPop())
                  IconButton(
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(AppIcons.close),
                  ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      );
    }

    if (!wide) {
      final flat = [
        for (var s = 0; s < _sections.length; s++)
          for (var p = 0; p < _sections[s].pages.length; p++) (s, p),
      ];
      final selected = flat
          .indexWhere((e) => e.$1 == _section && e.$2 == _page)
          .clamp(0, flat.length - 1);
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        body: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(
                    AppSpacing.sm, AppSpacing.sm, AppSpacing.sm, 0)),
                child: Row(
                  children: [
                    if (Navigator.of(context).canPop())
                      IconButton(
                        tooltip: context.l10n.back,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(AppIcons.chevronBack),
                      ),
                    Expanded(
                      child: SkySectionHeader(
                        icon: AppIcons.code,
                        title: context.l10n.developerApi,
                        subtitle: context.l10n.keysModelsAndThePlatformCollection,
                        dense: true,
                      ),
                    ),
                    _orgPicker(),
                  ],
                ),
              ),
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(
                    AppSpacing.md, AppSpacing.sm, AppSpacing.md, AppSpacing.xs)),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: SegmentedTabBar(
                    alignment: AlignmentDirectional.centerStart,
                    labels: [
                      for (final e in flat)
                        context.l10n.data(_sections[e.$1].pages[e.$2].label),
                    ],
                    icons: [
                      for (final e in flat)
                        _sections[e.$1].pages[e.$2].icon,
                    ],
                    selectedIndex: selected,
                    onTap: (i) {
                      final e = flat[i];
                      _select(e.$1, e.$2);
                    },
                  ),
                ),
              ),
              if (!_loading && _error == null) _invitesBanner(scheme),
              Expanded(
                child: _loading || _error != null
                    ? body
                    : _pageBody(org, personal),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      body: SafeArea(
        child: Row(
          children: [
            SizedBox(
              width: 288,
              child: GlassSurface(
                overlay: true,
                borderRadius: BorderRadius.zero,
                border: false,
                child: ListView(
                  padding: context.insets(const EdgeInsets.fromLTRB(12, 18, 12, 24)),
                  children: [
                    Padding(
                      padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 8)),
                      child: SkySectionHeader(
                        icon: AppIcons.code,
                        title: context.l10n.developerApi,
                        subtitle: context.l10n.buildOnThisNode,
                        dense: true,
                      ),
                    ),
                    for (var s = 0; s < _sections.length; s++) ...[
                      Padding(
                        padding: context.insets(const EdgeInsets.fromLTRB(16, 18, 16, 6)),
                        child: EyebrowLabel(context.l10n.data(_sections[s].label),
                            color: scheme.primary),
                      ),
                      for (var p = 0; p < _sections[s].pages.length; p++)
                        _DevNavTile(
                          page: _sections[s].pages[p],
                          selected: s == _section && p == _page,
                          onTap: () => _select(s, p),
                        ),
                    ],
                  ],
                ),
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
                        BorderRadius.circular(AppShape.innerOf(context) + 4),
                    side: context.surfaceEdge(SurfaceRole.card),
                  ),
                  child: contentChrome(body),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DevNavTile extends StatelessWidget {
  const _DevNavTile({
    required this.page,
    required this.selected,
    required this.onTap,
  });
  final _DevPage page;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = selected
        ? ThemeRoles.selectedInk(context)
        : scheme.onSurfaceVariant;
    return Padding(
      padding: context.insets(const EdgeInsets.symmetric(vertical: 1)),
      child: Material(
        color: selected ? ThemeRoles.selectedFill(context) : Colors.transparent,
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: SizedBox(
            height: 48,
            child: Row(
              children: [
                SizedBox(width: context.space(16)),
                Icon(selected ? page.selectedIcon : page.icon,
                    size: context.iconSize(22), color: color),
                SizedBox(width: context.space(12)),
                Expanded(
                  child: Text(
                    context.l10n.data(page.label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: context.text.body,
                      color: selected ? color : scheme.onSurface,
                      fontWeight:
                          selected ? context.weight(700) : context.weight(500),
                    ),
                  ),
                ),
                SizedBox(width: context.space(12)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

// ── shared bits ──────────────────────────────────────────────────────────────

// ── overview ─────────────────────────────────────────────────────────────────

// ── keys ─────────────────────────────────────────────────────────────────────

// ── usage ────────────────────────────────────────────────────────────────────

// ── logs ─────────────────────────────────────────────────────────────────────

// ── models ───────────────────────────────────────────────────────────────────

// ── playground ───────────────────────────────────────────────────────────────

// ── computers ────────────────────────────────────────────────────────────────

// ── storage ──────────────────────────────────────────────────────────────────

// ── team ─────────────────────────────────────────────────────────────────────

// ── platforms: the organization's product environments ──────────────────────

// ── platform API collection ──────────────────────────────────────────────────

// ── the workflow installer ───────────────────────────────────────────────────

