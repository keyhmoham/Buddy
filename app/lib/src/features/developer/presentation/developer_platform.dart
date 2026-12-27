import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../tools/presentation/elpian_app/elpian_app_view.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import '../../../data/providers.dart';

class Platforms extends Loaded {
  const Platforms({super.key, required super.org});
  @override
  ConsumerState<Platforms> createState() => _PlatformsState();
}

class _PlatformsState extends LoadedState<Platforms> {
  /// The id of the platform shown (null: the first).
  String? selected;

  @override
  Future<Json> fetch() async {
    final platforms = asJsonMaps((await call('platforms_list'))['platforms']);
    if (platforms.isEmpty) return {'platforms': platforms};
    final p = platforms.firstWhere((p) => p['id'] == selected,
        orElse: () => platforms.first);
    selected = '${p['id']}';
    final Json ref = {'platform': selected};
    final stats = await call('platform_stats', ref);
    final users = await call('platform_users', {...ref, 'limit': 50});
    final frontend = asJsonMap(p['frontend']);
    Json build = const {};
    if (frontend.isNotEmpty && frontend['ui'] != 'web') {
      try {
        build = asJsonMap((await call('platform_client_status', ref))['build']);
      } catch (_) {
        // An older node: no platform apps.
      }
    }
    return {
      'platform': p,
      ...stats,
      'platforms': platforms,
      'users': users['users'],
      'clientBuild': build,
    };
  }

  /// Shows platform [id].
  Future<void> _select(String id) async {
    if (id == selected) return;
    selected = id;
    _godot = null;
    await reload();
  }

  Future<void> _rename(Json platform) async {
    final name = await ask(context, context.l10n.renamePlatform, context.l10n.name,
        initial: '${platform['name']}');
    if (name == null || name.trim().isEmpty) return;
    await change(() => call('platform_rename',
        {'platform': '${platform['id']}', 'name': name.trim()}));
  }

  Future<void> _delete(Json platform) async {
    final ok = await confirm(
        context,
        context.l10n.delete("${platform['name']}"),
        context.l10n.newSignUpsToStopAnd("${platform['slug']}"),
        action: context.l10n.delete2);
    if (!ok) return;
    selected = null;
    await change(
        () => call('platform_delete', {'platform': '${platform['id']}'}));
  }

  /// Picks an app the space agents built and publishes it as the platform's
  /// frontend.
  Future<void> _publishFrontend() async {
    final List<Json> apps;
    try {
      apps = asJsonMaps((await call('platform_frontend_apps'))['apps']);
    } catch (e) {
      if (mounted) snack(context, '$e');
      return;
    }
    if (!mounted) return;
    final picked = await showAppDialog<Json>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(context.l10n.publishAFrontend),
        content: SizedBox(
          width: 460,
          child: apps.isEmpty
              ? Text(
                  context.l10n.noAppsToPublishYetIn)
              : ListView(shrinkWrap: true, children: [
                  for (final a in apps)
                    QuietTile(
                      icon: a['ui'] == 'web'
                          ? AppIcons.appWindow
                          : AppIcons.miniApps,
                      label: '${a['title']}',
                      subtitle: _frontendSubtitle(a),
                      trailing: a['audience'] == 'platform'
                          ? Chip(label: Text(context.l10n.builtForPlatforms))
                          : null,
                      onTap: () => Navigator.pop(context, a),
                    ),
                ]),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel)),
        ],
      ),
    );
    if (picked == null || !mounted) return;
    final ok = await confirm(
        context,
        context.l10n.publish2("${picked['title']}"),
        context.l10n.thePlatformSPeopleWillOpen,
        action: context.l10n.publish);
    if (!ok) return;
    await change(() => call('platform_frontend_publish',
        {'platform': selected, 'proxy': '${picked['proxy_id']}'}));
  }

  /// Opens the published frontend as the platform's people see it: an
  /// Elpian app runs here natively; a web app opens in the browser (signed
  /// out, as a visitor, until signed in on the page).
  Future<void> _openFrontend(Json frontend) async {
    final url = '${frontend['url']}';
    if (frontend['ui'] == 'web') {
      final base = ref.read(buddyServiceProvider).client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
      final ok = await launchUrl(Uri.parse('$base$url'),
          mode: LaunchMode.externalApplication);
      if (!ok && mounted) snack(context, context.l10n.couldNotOpen2(base, url));
      return;
    }
    final title = '${frontend['title']}';
    await Navigator.of(context).push(MaterialPageRoute<void>(
      builder: (context) => Scaffold(
        appBar: PageAppBar(title: Text(title)),
        body: ElpianAppView(
          page: url,
          entry: '${frontend['entry'] ?? ''}'.isEmpty
              ? 'elpian/app.js'
              : '${frontend['entry']}',
          title: title,
        ),
      ),
    ));
  }

  Future<void> _unpublishFrontend() async {
    final ok = await confirm(context, context.l10n.takeTheFrontendDown,
        context.l10n.thePlatformSPeopleWillNo,
        action: context.l10n.takeDown);
    if (!ok) return;
    await change(
        () => call('platform_frontend_unpublish', {'platform': selected}));
  }

  Widget _frontendCard(BuildContext context, Json platform) {
    final scheme = Theme.of(context).colorScheme;
    final frontend = asJsonMap(platform['frontend']);
    if (frontend.isEmpty) {
      return DeveloperCard(
        title: context.l10n.frontend,
        icon: AppIcons.appWindow,
        trailing: FilledButton.icon(
            onPressed: _publishFrontend,
            icon: Icon(AppIcons.upload, size: context.iconSize(18)),
            label: Text(context.l10n.publish)),
        child: Text(
            context.l10n.publishAnAppTheAgentsOf,
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
      );
    }
    final wiring = asJsonMap(frontend['wiring']);
    final agents = asJsonMaps(wiring['agents']);
    final tools = asJsonMaps(wiring['apps']);
    return DeveloperCard(
      title: context.l10n.frontend,
      icon: AppIcons.appWindow,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            tooltip: context.l10n.open,
            onPressed: () => _openFrontend(frontend),
            icon: const Icon(AppIcons.externalLink)),
        IconButton(
            tooltip: context.l10n.publishAnotherApp,
            onPressed: _publishFrontend,
            icon: const Icon(AppIcons.arrowLeftRight)),
        IconButton(
            tooltip: context.l10n.takeDown,
            onPressed: _unpublishFrontend,
            icon: const Icon(AppIcons.eyeOff)),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        QuietTile(
          icon: frontend['ui'] == 'web'
              ? AppIcons.appWindow
              : AppIcons.miniApps,
          label: '${frontend['title']}',
          subtitle: frontend['ui'] == 'web'
              ? context.l10n.webApp
              : context.l10n.elpianAppRunsNativelyInBuddy,
          trailing: IconButton(
            tooltip: context.l10n.copyAddress,
            onPressed: () =>
                Clipboard.setData(ClipboardData(text: '${frontend['url']}')),
            icon: Icon(AppIcons.copy, size: context.iconSize(18)),
          ),
        ),
        SizedBox(height: context.space(AppSpacing.xs)),
        SelectableText('${frontend['url']}',
            style: TextStyle(
                fontFamily: 'monospace',
                fontSize: context.text.label,
                color: scheme.onSurface)),
        SizedBox(height: context.space(AppSpacing.sm)),
        Text(context.l10n.inTheLoop, style: Theme.of(context).textTheme.titleSmall),
        SizedBox(height: context.space(AppSpacing.xs)),
        if (agents.isEmpty && tools.isEmpty)
          Text(context.l10n.thisAppUsesNoAgentsOr,
              style: TextStyle(color: scheme.onSurfaceVariant))
        else
          Wrap(spacing: context.space(AppSpacing.xs), runSpacing: context.space(AppSpacing.xs), children: [
            for (final a in agents)
              Chip(
                  avatar: Icon(AppIcons.bot, size: context.iconSize(16)),
                  label: Text('${a['name']}')),
            for (final t in tools)
              Chip(
                  avatar: Icon(AppIcons.puzzle, size: context.iconSize(16)),
                  label: Text('${t['display_name'] ?? t['name']}')),
          ]),
        SizedBox(height: context.space(AppSpacing.sm)),
        Text(
            context.l10n.peopleOfThisPlatformReachOnly,
            style: TextStyle(
                fontSize: context.text.label, color: scheme.onSurfaceVariant, height: 1.35)),
      ]),
    );
  }

  /// Whether the next build carries the Godot engine (null: as the last
  /// build had it, off for the first).
  bool? _godot;

  Future<void> _buildClient(bool godot) async {
    await change(() => call(
        'platform_client_build', {'platform': selected, 'godot': godot}));
    _godot = null;
  }

  /// The platform's own Android app: the lightweight Elpian client built
  /// for its published Elpian frontend, which anyone can install.
  Widget? _clientCard(BuildContext context, Json platform) {
    final frontend = asJsonMap(platform['frontend']);
    if (frontend.isEmpty || frontend['ui'] == 'web') return null;
    final scheme = Theme.of(context).colorScheme;
    final client = asJsonMap(platform['client']);
    final build = asJsonMap(data['clientBuild']);
    final state = '${build['state'] ?? 'none'}';
    final base =
        ref.read(buddyServiceProvider).client.baseUrl.replaceFirst(RegExp(r'/+$'), '');
    final link = client.isEmpty ? '' : '$base${client['url']}';
    final building = state == 'building';
    final godot = _godot ?? client['godot'] == true;
    return DeveloperCard(
      title: context.l10n.androidApp,
      icon: Icons.android_rounded,
      trailing: Row(mainAxisSize: MainAxisSize.min, children: [
        if (building)
          IconButton(
              tooltip: context.l10n.refresh,
              onPressed: reload,
              icon: const Icon(AppIcons.refreshCw)),
        FilledButton.icon(
            onPressed: building ? null : () => _buildClient(godot),
            icon: Icon(AppIcons.wrench, size: context.iconSize(18)),
            label: Text(client.isEmpty ? context.l10n.build : context.l10n.buildAgain)),
      ]),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            context.l10n.aLightweightAppOfThisPlatform,
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
        AppSwitchTile(
          key: const ValueKey('client-godot'),
          contentPadding: EdgeInsets.zero,
          value: godot,
          onChanged: building ? null : (v) => setState(() => _godot = v),
          title: Text(context.l10n.n3dScenesGodotEngine),
          subtitle: Text(
              godot
                  ? context.l10n.theNextBuildCarriesTheGodot
                  : context.l10n.offAScene3dShowsItsPlaceholder,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant)),
        ),
        SizedBox(height: context.space(AppSpacing.xs)),
        if (client.isNotEmpty) ...[
          QuietTile(
            icon: AppIcons.download,
            label: client['godot'] == true
                ? context.l10n.versionNumberWithGodot('${client['version']}')
                : context.l10n.versionNumber('${client['version']}'),
            subtitle:
                context.l10n.mb(((client['size'] as num? ?? 0) / (1 << 20)).toStringAsFixed(1), "${client['appId']}"),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: context.l10n.copyDownloadAddress,
                onPressed: () => Clipboard.setData(ClipboardData(text: link)),
                icon: Icon(AppIcons.copy, size: context.iconSize(18)),
              ),
              IconButton(
                tooltip: context.l10n.download,
                onPressed: () => launchUrl(Uri.parse(link),
                    mode: LaunchMode.externalApplication),
                icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
              ),
            ]),
          ),
          SelectableText(link,
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: context.text.label,
                  color: scheme.onSurface)),
          SizedBox(height: context.space(AppSpacing.xs)),
        ],
        if (building)
          Row(children: [
            const SizedBox.square(
                dimension: 16,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: context.space(AppSpacing.xs)),
            Expanded(
                child: Text(context.l10n.building("${build['version'] ?? ''}", "${build['step'] ?? 'starting'}"))),
          ])
        else if (state == 'failed') ...[
          Text(context.l10n.theLastBuildFailed("${build['error'] ?? ''}"),
              style: TextStyle(color: scheme.error)),
          if ('${build['log'] ?? ''}'.isNotEmpty)
            SelectableText('${build['log']}',
                maxLines: 8,
                style: TextStyle(
                    fontFamily: 'monospace',
                    fontSize: context.text.small,
                    color: scheme.onSurfaceVariant)),
        ] else if (client.isEmpty)
          Text(context.l10n.notBuiltYet,
              style: TextStyle(color: scheme.onSurfaceVariant)),
      ]),
    );
  }

  Future<void> _create() async {
    final name = await ask(context, context.l10n.newPlatform, context.l10n.name,
        hint: context.l10n.acme, action: context.l10n.next);
    if (name == null || name.trim().isEmpty || !mounted) return;
    final slug = await ask(context, context.l10n.slug, context.l10n.urlSlug,
        hint: 'acme', action: context.l10n.create);
    if (slug == null || slug.trim().isEmpty) return;
    await change(() async {
      final made = await call(
          'platform_create', {'name': name.trim(), 'slug': slug.trim()});
      final id = asJsonMap(made['platform'])['id'];
      if (id != null) selected = '$id';
    });
  }

  /// The organization's platforms, one chosen, and a way to add another.
  Widget _picker(BuildContext context, List<Json> platforms) {
    final scheme = Theme.of(context).colorScheme;
    return DeveloperCard(
      title: context.l10n.platforms,
      icon: AppIcons.layers,
      trailing: FilledButton.icon(
          onPressed: _create,
          icon: Icon(AppIcons.plus, size: context.iconSize(18)),
          label: Text(context.l10n.newPlatform)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            context.l10n.eachPlatformIsAnIsolatedProduct,
            style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
        SizedBox(height: context.space(AppSpacing.sm)),
        Wrap(spacing: context.space(AppSpacing.xs), runSpacing: context.space(AppSpacing.xs), children: [
          for (final p in platforms)
            ChoiceChip(
                label: Text('${p['name']}'),
                selected: p['id'] == selected,
                onSelected: (_) => _select('${p['id']}')),
        ]),
      ]),
    );
  }

  @override
  Widget content(BuildContext context) {
    final platform = asJsonMap(data['platform']);
    final platforms = asJsonMaps(data['platforms']);
    final scheme = Theme.of(context).colorScheme;
    if (platform.isEmpty) {
      return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
        DeveloperCard(
          title: context.l10n.noPlatformYet,
          icon: AppIcons.layers,
          trailing: FilledButton.icon(
              onPressed: _create,
              icon: Icon(AppIcons.plus, size: context.iconSize(18)),
              label: Text(context.l10n.create)),
          child: Text(
              context.l10n.createAnIsolatedProductEnvironmentFor,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
        ),
      ]);
    }
    final users = asJsonMaps(data['users']);
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      _picker(context, platforms),
      DeveloperCard(
        title: '${platform['name']}',
        icon: AppIcons.layers,
        trailing: Row(mainAxisSize: MainAxisSize.min, children: [
          Text('@${platform['slug']}',
              style: TextStyle(
                  fontFamily: 'monospace',
                  color: scheme.onSurfaceVariant,
                  fontWeight: context.weight(600))),
          IconButton(
              tooltip: context.l10n.rename,
              onPressed: () => _rename(platform),
              icon: Icon(AppIcons.pencil, size: context.iconSize(18))),
          IconButton(
              tooltip: context.l10n.delete2,
              onPressed: () => _delete(platform),
              icon: Icon(AppIcons.trash2, size: context.iconSize(18))),
        ]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Wrap(spacing: context.space(24), runSpacing: context.space(16), children: [
            Figure(context.l10n.users, count(data['users'] is num ? data['users'] : users.length)),
            Figure(context.l10n.spaces, count(data['spaces'])),
            Figure(context.l10n.agentsApps, count(data['bots'])),
          ]),
          SizedBox(height: context.space(AppSpacing.sm)),
          Text(
              platform['mainAccess'] == true
                  ? context.l10n.bridgedToMainBuddyYourUsers
                  : context.l10n.isolatedOnlyThisPlatformSAccounts,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
          SizedBox(height: context.space(AppSpacing.xs)),
          SelectableText(
              context.l10n.authRegisterLoginOauthWithPlatform("${platform['slug']}"),
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: context.text.label,
                  color: scheme.onSurface)),
        ]),
      ),
      _frontendCard(context, platform),
      ?_clientCard(context, platform),
      DeveloperCard(
        title: context.l10n.localUsers,
        icon: AppIcons.people,
        child: users.isEmpty
            ? empty(context,
                context.l10n.noPlatformLocalAccountsYetThey)
            : Column(children: [
                for (final u in users)
                  QuietTile(
                    icon: AppIcons.person,
                    label: '@${u['handle']}',
                    subtitle: '${u['email']} · ${u['status']}',
                  ),
              ]),
      ),
    ]);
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
    if (names.isNotEmpty) 'uses ${names.join(', ')}',
  ].join(' · ');
}

class Platform extends Loaded {
  const Platform({super.key});
  @override
  ConsumerState<Platform> createState() => _PlatformState();
}

class _PlatformState extends LoadedState<Platform> {
  final search = TextEditingController();
  String ns = 'all';

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  /// Expo has no developer.platform_catalog; list actions via admin.actions_list.
  Future<Json> fetch() async {
    final raw = await ref.read(buddyServiceProvider).invokeAction('admin', 'actions_list');
    final map = raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{};
    final namespaces = <Map<String, dynamic>>[];
    for (final n in (map['namespaces'] as List? ?? const [])) {
      if (n is! Map) continue;
      final name = '${n['namespace'] ?? n['name'] ?? ''}';
      final actions = <Map<String, dynamic>>[];
      for (final a in (n['actions'] as List? ?? const [])) {
        if (a is! Map) continue;
        actions.add({
          'name': '${a['name'] ?? ''}',
          'summary': '${a['summary'] ?? ''}',
          'path': '/v1/$name/${a['name'] ?? ''}',
        });
      }
      namespaces.add({'name': name, 'actions': actions});
    }
    return {'namespaces': namespaces};
  }

  @override
  Widget content(BuildContext context) {
    final namespaces = asJsonMaps(data['namespaces']);
    final names = [for (final n in namespaces) '${n['name']}']..sort();
    final q = search.text.toLowerCase().trim();
    final shown = namespaces.where((n) {
      if (ns != 'all' && n['name'] != ns) return false;
      if (q.isEmpty) return true;
      final hay = StringBuffer('${n['name']}');
      for (final a in asJsonMaps(n['actions'])) {
        hay.write(' ${a['name']} ${a['summary']} ${a['path']}');
      }
      return hay.toString().toLowerCase().contains(q);
    }).toList();
    final total = namespaces.fold<int>(
        0, (sum, n) => sum + asJsonMaps(n['actions']).length);
    final scheme = Theme.of(context).colorScheme;
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      DeveloperCard(
        title: context.l10n.platformCollection,
        icon: AppIcons.hub,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              context.l10n.everyNonAdminProductActionOn,
              style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
          SizedBox(height: context.space(AppSpacing.sm)),
          SelectableText(
              'POST ${kDeveloperApiBase.isEmpty ? '/v1/platform' : '$kDeveloperApiBase/platform'}/{namespace}/{action}\n'
              'Authorization: Bearer dk_live_…\n'
              'Content-Type: application/json',
              style: TextStyle(
                  fontFamily: 'monospace',
                  fontSize: context.text.label,
                  color: scheme.onSurface,
                  height: 1.45)),
          SizedBox(height: context.space(AppSpacing.sm)),
          Text(
              context.l10n.actionsAcrossNamespacesNodeAdministrationAdm(count(total), namespaces.length),
              style: TextStyle(
                  fontSize: context.text.label, color: scheme.onSurfaceVariant)),
        ]),
      ),
      TextField(
          controller: search,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              prefixIcon: const Icon(AppIcons.search),
              hintText: context.l10n.searchNamespaceOrAction)),
      SizedBox(height: context.space(AppSpacing.sm)),
      Wrap(spacing: context.space(AppSpacing.xs), runSpacing: context.space(AppSpacing.xs), children: [
        for (final t in ['all', ...names])
          ChoiceChip(
              label: Text(t),
              selected: ns == t,
              onSelected: (_) => setState(() => ns = t)),
      ]),
      SizedBox(height: context.space(AppSpacing.md)),
      if (shown.isEmpty) empty(context, context.l10n.noActionsMatch),
      for (final n in shown)
        DeveloperCard(
          title: '${n['name']}',
          icon: AppIcons.folderOpen,
          trailing: Text('${asJsonMaps(n['actions']).length}',
              style: TextStyle(
                  fontWeight: context.weight(700),
                  color: scheme.onSurfaceVariant)),
          child: Column(
            children: [
              for (final a in asJsonMaps(n['actions']))
                if (q.isEmpty ||
                    '${a['name']} ${a['summary']} ${a['path']}'
                        .toLowerCase()
                        .contains(q))
                  QuietTile(
                    icon: AppIcons.zap,
                    label: '${a['name']}',
                    subtitle: [
                      if ('${a['summary'] ?? ''}'.isNotEmpty) '${a['summary']}',
                      '${a['path']}',
                    ].join(' · '),
                    trailing: IconButton(
                      tooltip: context.l10n.copyPath,
                      onPressed: () => Clipboard.setData(
                          ClipboardData(text: '${a['path']}')),
                      icon: Icon(AppIcons.copy, size: context.iconSize(18)),
                    ),
                  ),
            ],
          ),
        ),
    ]);
  }
}
