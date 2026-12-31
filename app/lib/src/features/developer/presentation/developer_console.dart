import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/scroll_edges.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_frame.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/navigation/app_paths.dart';
import '../data/developer_reads.dart';
import 'developer_computers.dart';
import 'developer_keys.dart';
import 'developer_pages.dart';
import 'developer_platform.dart';
import 'developer_playground.dart';
import 'developer_workflows.dart';

/// The developer console: the person's organizations and, for the one
/// picked, its API keys, usage, request logs, models, team, computers,
/// storage and a playground. It talks to the `developer` namespace signed in
/// as the person; the API itself is called with the keys made here.
class DeveloperConsole extends ConsumerStatefulWidget {
  const DeveloperConsole({super.key, this.page = '', this.onPage});

  /// The page it shows by its name in the address; the first without one.
  final String page;

  /// The person went to another page.
  final ValueChanged<String>? onPage;

  @override
  ConsumerState<DeveloperConsole> createState() => _DeveloperConsoleState();
}

typedef _Page = ({String label, String hint, IconData icon});

class _DeveloperConsoleState extends ConsumerState<DeveloperConsole> {
  static const List<({String label, List<_Page> pages})> _sections = [
    (
      label: 'Workspace',
      pages: [
        (label: 'Overview', hint: 'Balance, caps and how to call the API', icon: AppIcons.layoutDashboard),
        (label: 'API keys', hint: 'Secrets that call the developer host', icon: AppIcons.keyRound),
        (label: 'Team', hint: 'People in this organization', icon: AppIcons.people),
      ],
    ),
    (
      label: 'Metering',
      pages: [
        (label: 'Usage', hint: 'Spend and volume over time', icon: AppIcons.chartLine),
        (label: 'Logs', hint: 'Recent requests for this organization', icon: AppIcons.receiptText),
      ],
    ),
    (
      label: 'Models',
      pages: [
        (label: 'Catalog', hint: 'Models this node offers', icon: AppIcons.brain),
        (label: 'Playground', hint: 'Try a model against this organization', icon: AppIcons.flaskConical),
      ],
    ),
    (
      label: 'Compute',
      pages: [
        (label: 'Computers', hint: 'Linux machines driven through the API', icon: AppIcons.monitor),
        (label: 'Storage', hint: 'Files uploaded through the API', icon: AppIcons.cloud),
      ],
    ),
    (
      label: 'Build',
      pages: [
        (label: 'Platforms', hint: 'Your isolated product environments and their users', icon: AppIcons.layers),
        (label: 'Platform API', hint: 'Every non-admin action for a full Tooti client', icon: AppIcons.hub),
        (label: 'Workflows', hint: 'Install a whole product from one JSON document', icon: AppIcons.network),
      ],
    ),
  ];

  String _picked = 'personal';
  late int _section, _page;

  @override
  void initState() {
    super.initState();
    _show(_named(widget.page));
  }

  void _show((int, int) at) {
    _section = at.$1;
    _page = at.$2;
  }

  /// The section and the page in it that an address names.
  static (int, int) _named(String name) =>
      [
        for (final (s, section) in _sections.indexed)
          for (final (p, page) in section.pages.indexed)
            if (AppPaths.slug(page.label) == name) (s, p),
      ].firstOrNull ??
      (0, 0);

  @override
  void didUpdateWidget(DeveloperConsole old) {
    super.didUpdateWidget(old);
    if (widget.page != old.page) _show(_named(widget.page));
  }

  void _select(int section, int page) {
    setState(() => _show((section, page)));
    widget.onPage?.call(AppPaths.slug(_currentPage.label));
  }

  _Page get _currentPage => _sections[_section].pages[_page];

  Json get _known => ref.watch(developerOrgsProvider).value ?? const {};
  List<Json> get _orgs => asJsonMaps(_known['orgs']);
  List<Json> get _invites => asJsonMaps(_known['invites']);

  /// The organization shown: the person's own when the one they picked is gone.
  String get _org => _orgs.any((o) => '${o['id']}' == _picked) ? _picked : 'personal';

  void _readOrgs() => ref.invalidate(developerOrgsProvider);

  Json get _current => _orgs.firstWhere((o) => '${o['id']}' == _org, orElse: () => const {});

  Future<void> _createOrg() async {
    final name = await askText(
      context,
      title: context.l10n.newOrganization,
      label: context.l10n.name,
      hint: context.l10n.acmeLabs,
      action: context.l10n.create,
    );
    if (name == null || !mounted) return;
    try {
      final r = await ref.read(tootiServiceProvider).developer('org_create', {'name': name});
      if (!mounted) return;
      setState(() => _picked = '${asJsonMap(r['org'])['id']}');
      _readOrgs();
    } catch (e) {
      say(errorText(e));
    }
  }

  Future<void> _respond(Json invite, bool accept) async {
    try {
      await ref.read(tootiServiceProvider).developer('invite_respond', {'org': invite['org'], 'accept': accept});
      if (mounted) _readOrgs();
    } catch (e) {
      say(errorText(e));
    }
  }

  Widget _pageBody(String org, bool personal) {
    final role = '${_current['role'] ?? 'owner'}';
    return switch (('$_section', '$_page')) {
      ('0', '0') => DeveloperOverview(
        key: ValueKey('overview$org'),
        org: org,
        personal: personal,
        role: role,
        onOrgsChanged: _readOrgs,
      ),
      ('0', '1') => Keys(key: ValueKey('keys$org'), org: org),
      ('0', '2') => Team(key: ValueKey('team$org'), org: org, personal: personal),
      ('1', '0') => Usage(key: ValueKey('usage$org'), org: org),
      ('1', '1') => Logs(key: ValueKey('logs$org'), org: org),
      ('2', '0') => const Models(),
      ('2', '1') => Playground(key: ValueKey('play$org'), org: org),
      ('3', '0') => Computers(key: ValueKey('computers$org'), org: org),
      ('3', '1') => Storage(key: ValueKey('storage$org'), org: org),
      ('4', '0') => Platforms(key: ValueKey('platforms$org'), org: org),
      ('4', '1') => const Platform(),
      ('4', '2') => Workflows(key: ValueKey('workflows$org'), org: org),
      _ => const SizedBox.shrink(),
    };
  }

  /// Shows another organization, or makes one.
  Future<void> _switch() async {
    final picked = await showSettingsChoice<String>(
      context,
      title: context.l10n.developerSwitchOrganization,
      value: _org,
      choices: [
        for (final o in _orgs)
          AppChoice(
            '${o['id']}',
            context.l10n.dataLoose('${o['name']}'),
            hint: wordOf(context, o['role']),
            icon: '${o['id']}' == 'personal' ? AppIcons.person : AppIcons.people,
          ),
        AppChoice('+', context.l10n.newOrganization, icon: AppIcons.plus),
      ],
    );
    if (picked == null || !mounted) return;
    picked == '+' ? await _createOrg() : setState(() => _picked = picked);
  }

  /// Whose console it is, over its menu.
  Widget _whose(BuildContext context) => Builder(
    builder: (context) => ListCard(
      children: [
        AppRow(
          leading: IconTile(_org == 'personal' ? AppIcons.person : AppIcons.people, size: 36),
          title: context.l10n.dataLoose('${_current['name'] ?? ''}'),
          subtitle: Text(context.l10n.organization, style: AppRow.subtitleStyle(context)),
          onTap: _switch,
          end: Icon(AppIcons.chevronsUpDown, size: context.iconSize(18), color: context.palette.muted),
        ),
      ],
    ),
  );

  Widget _invite(BuildContext context, Json invite) => AppRow(
    leading: const IconTile(AppIcons.userRoundPlus),
    title: context.l10n.invitedYouToAs(
      "${invite['invitedBy']}",
      "${invite['name']}",
      wordOf(context, invite['role']).toLowerCase(),
    ),
    titleLines: 3,
    end: Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        IconButton(
          tooltip: context.l10n.decline,
          onPressed: () => _respond(invite, false),
          icon: Icon(AppIcons.close, size: context.iconSize(20), color: context.palette.secondary),
        ),
        RowButton(label: context.l10n.join, onPressed: () => _respond(invite, true)),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    final page = _currentPage;
    final orgs = ref.watch(developerOrgsProvider);
    final gutter = MediaQuery.sizeOf(context).width < Breakpoints.compact ? 16.0 : 32.0;
    return ConsoleFrame(
      name: context.l10n.developerApi,
      groups: [
        for (final s in _sections) (label: s.label, pages: [for (final p in s.pages) (label: p.label, icon: p.icon)]),
      ],
      selected: (_section, _page),
      onSelect: _select,
      title: context.l10n.data(page.label),
      hint: context.l10n.data(page.hint),
      closeLabel: context.l10n.close,
      onClose: () => Navigator.of(context).maybePop(),
      menuTop: _orgs.isEmpty ? null : _whose(context),
      child: !orgs.hasValue && orgs.isLoading
          ? const SkeletonPage()
          : !orgs.hasValue
          ? Padding(
              padding: context.insets(EdgeInsets.symmetric(horizontal: gutter)),
              child: SettingsError(errorText(orgs.error!), onRetry: _readOrgs),
            )
          : ScrollEdges(
              top: // On the first page: an invitation is not about the others.
              _invites.isNotEmpty && (_section, _page) == (0, 0)
                  ? Padding(
                      padding: context.insets(EdgeInsets.fromLTRB(gutter, 4, gutter, 4)),
                      child: ListCard(children: [for (final invite in _invites) _invite(context, invite)]),
                    )
                  : null,
              child: _pageBody(_org, _org == 'personal'),
            ),
    );
  }
}
