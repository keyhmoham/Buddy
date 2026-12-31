import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';

class Platforms extends DeveloperPage {
  const Platforms({super.key, required super.org});
  @override
  ConsumerState<Platforms> createState() => _PlatformsState();
}

class _PlatformsState extends DeveloperPageState<Platforms> {
  /// The id of the platform shown.
  String get selected => '${asJsonMap(data['platform'])['id'] ?? ''}';

  void _pick(String id) => ref.read(developerPlatformProvider.notifier).pick(id);

  @override
  DeveloperRead get read => developerPlatformsProvider(widget.org);

  /// Shows platform [id].
  void _select(String id) {
    if (id == selected) return;
    setState(() => _godot = null);
    _pick(id);
  }

  Future<void> _rename(Json platform) async {
    final name = await askText(
      context,
      title: context.l10n.renamePlatform,
      label: context.l10n.name,
      initial: '${platform['name']}',
    );
    if (name == null) return;
    await change(() => call('platform_rename', {'platform': '${platform['id']}', 'name': name}));
  }

  Future<void> _delete(Json platform) async {
    final ok = await askFirst(
      context,
      title: context.l10n.delete("${platform['name']}"),
      text: context.l10n.newSignUpsToStopAnd("${platform['slug']}"),
      action: context.l10n.delete2,
      danger: true,
    );
    if (!ok) return;
    await change(() async {
      await call('platform_delete', {'platform': '${platform['id']}'});
      _pick('');
    });
  }

  /// Picks an app the space agents built and publishes it as the platform's
  /// frontend.
  Future<void> _publishFrontend() async {
    final List<Json> apps;
    try {
      apps = asJsonMaps((await call('platform_frontend_apps'))['apps']);
    } catch (e) {
      say(errorText(e));
      return;
    }
    if (!mounted) return;
    if (apps.isEmpty) {
      return showNote(context, title: context.l10n.publishAFrontend, text: context.l10n.noAppsToPublishYetIn);
    }
    final picked = await showSettingsChoice<Json>(
      context,
      title: context.l10n.publishAFrontend,
      value: const {},
      choices: [
        for (final a in apps)
          AppChoice(
            a,
            '${a['title']}',
            icon: a['ui'] == 'web' ? AppIcons.appWindow : AppIcons.miniApps,
            hint: [_frontendSubtitle(a), if (a['audience'] == 'platform') context.l10n.builtForPlatforms].join(' · '),
          ),
      ],
    );
    if (picked == null || !mounted) return;
    final ok = await askFirst(
      context,
      title: context.l10n.publish2("${picked['title']}"),
      text: context.l10n.thePlatformSPeopleWillOpen,
      action: context.l10n.publish,
    );
    if (!ok) return;
    await change(() => call('platform_frontend_publish', {'platform': selected, 'proxy': '${picked['proxy_id']}'}));
  }

  /// Opens the published frontend as the platform's people see it: an
  /// Elpian app runs here natively; a web app opens in the browser (signed
  /// out, as a visitor, until signed in on the page).
  Future<void> _openFrontend(Json frontend) async {
    final url = '${frontend['url']}';
    if (frontend['ui'] == 'web') {
      final base = ref.read(tootiServiceProvider).client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final ok = await launchUrl(Uri.parse('$base$url'), mode: LaunchMode.externalApplication);
      if (!ok && mounted) say(context.l10n.couldNotOpen2(base, url));
      return;
    }
    final title = '${frontend['title']}';
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        builder: (context) => Scaffold(
          appBar: PageAppBar(title: Text(title)),
          body: ElpianAppView(
            page: url,
            entry: '${frontend['entry'] ?? ''}'.isEmpty ? 'elpian/app.js' : '${frontend['entry']}',
            title: title,
          ),
        ),
      ),
    );
  }

  Future<void> _unpublishFrontend() async {
    final ok = await askFirst(
      context,
      title: context.l10n.takeTheFrontendDown,
      text: context.l10n.thePlatformSPeopleWillNo,
      action: context.l10n.takeDown,
      danger: true,
    );
    if (!ok) return;
    await change(() => call('platform_frontend_unpublish', {'platform': selected}));
  }

  Widget _frontendPart(BuildContext context, Json platform) {
    final l10n = context.l10n;
    final frontend = asJsonMap(platform['frontend']);
    if (frontend.isEmpty) {
      return ConsoleList(
        title: l10n.frontend,
        trailing: PageActions([PageAction(l10n.publish, AppIcons.upload, _publishFrontend, main: true)]),
        empty: l10n.developerNoFrontend,
        emptyText: l10n.publishAnAppTheAgentsOf,
        emptyIcon: AppIcons.appWindow,
        rows: const [],
      );
    }
    final wiring = asJsonMap(frontend['wiring']);
    final used = [
      for (final a in asJsonMaps(wiring['agents'])) '${a['name']}',
      for (final t in asJsonMaps(wiring['apps'])) '${t['display_name'] ?? t['name']}',
    ];
    final web = frontend['ui'] == 'web';
    return ConsoleList(
      title: l10n.frontend,
      empty: '',
      rows: [
        ConsoleRow(
          leading: IconTile(web ? AppIcons.appWindow : AppIcons.miniApps),
          title: '${frontend['title']}',
          subtitle: '${frontend['url']}',
          copyable: true,
          actions: [
            RowAction(l10n.open, AppIcons.externalLink, () => _openFrontend(frontend), first: true),
            copyAction(l10n.copyAddress, '${frontend['url']}'),
            RowAction(l10n.publishAnotherApp, AppIcons.arrowLeftRight, _publishFrontend),
            RowAction(l10n.takeDown, AppIcons.eyeOff, _unpublishFrontend, danger: true),
          ],
        ),
        DeveloperNote(
          icon: AppIcons.bot,
          title: used.isEmpty ? l10n.thisAppUsesNoAgentsOr : used.join(', '),
          text: used.isEmpty ? '' : l10n.peopleOfThisPlatformReachOnly,
        ),
      ],
    );
  }

  /// Whether the next build carries the Godot engine (null: as the last
  /// build had it, off for the first).
  bool? _godot;

  Future<void> _buildClient(bool godot) async {
    await change(() => call('platform_client_build', {'platform': selected, 'godot': godot}));
    _godot = null;
  }

  /// The platform's own Android app: a small client built for its published
  /// frontend, which anyone can install.
  Widget? _clientPart(BuildContext context, Json platform) {
    final frontend = asJsonMap(platform['frontend']);
    if (frontend.isEmpty || frontend['ui'] == 'web') return null;
    final l10n = context.l10n;
    final client = asJsonMap(platform['client']);
    final build = asJsonMap(data['clientBuild']);
    final base = ref.read(tootiServiceProvider).client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final link = client.isEmpty ? '' : '$base${client['url']}';
    final building = build['state'] == 'building';
    final failed = build['state'] == 'failed';
    final godot = _godot ?? client['godot'] == true;
    final log = '${build['log'] ?? ''}'.trim();
    return ConsoleList(
      title: l10n.androidApp,
      subtitle: l10n.aLightweightAppOfThisPlatform,
      trailing: PageActions([
        if (building) PageAction(l10n.refresh, AppIcons.refreshCw, reload),
        PageAction(
          client.isEmpty ? l10n.build : l10n.buildAgain,
          AppIcons.wrench,
          building ? null : () => _buildClient(godot),
          main: true,
        ),
      ]),
      empty: '',
      rows: [
        if (client.isNotEmpty)
          ConsoleRow(
            leading: const IconTile(AppIcons.smartphone),
            title: client['godot'] == true
                ? l10n.versionNumberWithGodot('${client['version']}')
                : l10n.versionNumber('${client['version']}'),
            subtitle: l10n.mb(((client['size'] as num? ?? 0) / (1 << 20)).toStringAsFixed(1), "${client['appId']}"),
            actions: [
              RowAction(
                l10n.download,
                AppIcons.download,
                () => launchUrl(Uri.parse(link), mode: LaunchMode.externalApplication),
                first: true,
              ),
              copyAction(l10n.copyDownloadAddress, link),
            ],
          )
        else if (!building && !failed)
          DeveloperNote(icon: AppIcons.smartphone, title: l10n.notBuiltYet, text: ''),
        if (building)
          DeveloperNote(
            icon: AppIcons.wrench,
            title: l10n.building("${build['version'] ?? ''}", "${build['step'] ?? 'starting'}"),
            text: '',
            end: const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2)),
          ),
        if (failed)
          DeveloperNote(
            icon: AppIcons.circleAlert,
            title: l10n.theLastBuildFailed("${build['error'] ?? ''}"),
            text: '',
          ),
        if (failed && log.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.all(12)),
            child: CopyBox(log, label: l10n.log),
          ),
        QuietSwitchTile(
          key: const ValueKey('client-godot'),
          icon: AppIcons.package,
          label: l10n.n3dScenesGodotEngine,
          subtitle: godot ? l10n.theNextBuildCarriesTheGodot : l10n.offAScene3dShowsItsPlaceholder,
          value: godot,
          onChanged: building ? null : (v) => setState(() => _godot = v),
        ),
      ],
    );
  }

  Future<void> _create() async {
    final typed = await askTexts(
      context,
      title: context.l10n.newPlatform,
      action: context.l10n.create,
      fields: [
        AskField(context.l10n.name, hint: context.l10n.acme),
        AskField(context.l10n.slug, hint: 'acme', help: context.l10n.urlSlug, code: true),
      ],
    );
    if (typed == null) return;
    await change(() async {
      final made = await call('platform_create', {'name': typed.first, 'slug': typed.last});
      final id = asJsonMap(made['platform'])['id'];
      if (id != null) _pick('$id');
    });
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final platform = asJsonMap(data['platform']);
    if (platform.isEmpty) {
      return [
        NothingHere(
          icon: AppIcons.layers,
          title: l10n.noPlatformYet,
          text: l10n.createAnIsolatedProductEnvironmentFor,
          below: WideButton(label: l10n.newPlatform, icon: AppIcons.plus, onPressed: _create),
        ),
      ];
    }
    final platforms = asJsonMaps(data['platforms']);
    final users = asJsonMaps(data['users']);
    return [
      DeveloperStack([
        ConsoleTitle(
          l10n.platforms,
          subtitle: l10n.eachPlatformIsAnIsolatedProduct,
          trailing: PageActions([PageAction(l10n.newPlatform, AppIcons.plus, _create, main: true)]),
        ),
        if (platforms.length > 1)
          ConsoleFilters<String>(
            options: [for (final p in platforms) ConsoleFilter('${p['id']}', '${p['name']}')],
            selected: selected,
            onSelected: _select,
          ),
        ListCard(
          children: [
            ConsoleRow(
              leading: const IconTile(AppIcons.layers),
              title: '${platform['name']}',
              subtitle: atName(platform['slug']),
              actions: [
                RowAction(l10n.rename, AppIcons.pencil, () => _rename(platform)),
                RowAction(l10n.delete2, AppIcons.trash2, () => _delete(platform), danger: true),
              ],
            ),
            DeveloperNote(
              icon: platform['mainAccess'] == true ? AppIcons.globe : AppIcons.shieldCheck,
              title: platform['mainAccess'] == true
                  ? l10n.bridgedToMainTootiYourUsers
                  : l10n.isolatedOnlyThisPlatformSAccounts,
              text: l10n.authRegisterLoginOauthWithPlatform("${platform['slug']}"),
            ),
          ],
        ),
        ConsoleGrid(
          maxColumns: 3,
          children: [
            ConsoleFigure(
              icon: AppIcons.people,
              label: l10n.users,
              value: count(data['users'] is num ? data['users'] : users.length),
            ),
            ConsoleFigure(icon: AppIcons.layoutDashboard, label: l10n.spaces, value: count(data['spaces'])),
            ConsoleFigure(icon: AppIcons.bot, label: l10n.agentsApps, value: count(data['bots'])),
          ],
        ),
      ]),
      _frontendPart(context, platform),
      ?_clientPart(context, platform),
      ConsoleList(
        title: l10n.localUsers,
        empty: l10n.developerNoUsers,
        emptyText: l10n.noPlatformLocalAccountsYetThey,
        emptyIcon: AppIcons.people,
        rows: [
          for (final u in users)
            ConsoleRow(
              leading: AppAvatar('${u['handle']}', size: context.metrics.avatar),
              title: atName(u['handle']),
              subtitle: '${u['email']}',
              status: '${u['status'] ?? ''}',
            ),
        ],
      ),
    ];
  }
}

String _frontendSubtitle(Json a) {
  final wiring = asJsonMap(a['wiring']);
  final names = [
    for (final x in asJsonMaps(wiring['agents'])) '${x['name']}',
    for (final x in asJsonMaps(wiring['apps'])) '${x['display_name'] ?? x['name']}',
  ];
  return [
    if ('${a['space_name'] ?? ''}'.isNotEmpty) '${a['space_name']}',
    a['ui'] == 'web' ? appL10n.web : 'Elpian',
    if (names.isNotEmpty) appL10n.developerUses(names.join(', ')),
  ].join(' · ');
}

class Platform extends DeveloperPage {
  const Platform({super.key});
  @override
  ConsumerState<Platform> createState() => _PlatformState();
}

class _PlatformState extends DeveloperPageState<Platform> {
  final search = TextEditingController();
  String ns = 'all';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  DeveloperRead get read => developerActionsProvider;

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    final namespaces = asJsonMaps(data['namespaces']);
    final names = [for (final n in namespaces) '${n['name']}']..sort();
    final q = search.text.toLowerCase().trim();
    bool found(Json n, Json a) => q.isEmpty || '${n['name']} ${a['summary']} ${a['path']}'.toLowerCase().contains(q);
    final shown = [
      for (final n in namespaces)
        if (ns == 'all' || n['name'] == ns)
          (
            '${n['name']}',
            [
              for (final a in asJsonMaps(n['actions']))
                if (found(n, a)) a,
            ],
          ),
    ].where((group) => group.$2.isNotEmpty).toList();
    final total = namespaces.fold<int>(0, (sum, n) => sum + asJsonMaps(n['actions']).length);
    return [
      ConsoleSection(
        title: l10n.platformCollection,
        subtitle:
            '${l10n.everyNonAdminProductActionOn} '
            '${l10n.actionsAcrossNamespacesNodeAdministrationAdm(count(total), namespaces.length)}',
        child: CopyBox(
          'POST ${kDeveloperApiBase.isEmpty ? '/v1/platform' : '$kDeveloperApiBase/platform'}/{namespace}/{action}\n'
          'Authorization: Bearer dk_live_…\n'
          'Content-Type: application/json',
        ),
      ),
      DeveloperStack([
        ConsoleSearchField(controller: search, hint: l10n.searchNamespaceOrAction, onChanged: (_) => setState(() {})),
        ConsoleFilters<String>(
          options: [ConsoleFilter('all', l10n.all), for (final t in names) ConsoleFilter(t, t)],
          selected: ns,
          onSelected: (t) => setState(() => ns = t),
        ),
        if (shown.isEmpty) ListCard(children: [ConsoleEmpty(l10n.noActionsMatch, '', icon: AppIcons.search)]),
      ]),
      for (final (name, actions) in shown)
        ConsoleList(
          title: '$name · ${localDigits(context, '${actions.length}')}',
          empty: '',
          rows: [
            for (final a in actions)
              ConsoleRow(
                title: '${a['name']}',
                subtitle: [if ('${a['summary'] ?? ''}'.isNotEmpty) '${a['summary']}', '${a['path']}'].join('\n'),
                actions: [copyAction(l10n.copyPath, '${a['path']}')],
              ),
          ],
        ),
    ];
  }
}
