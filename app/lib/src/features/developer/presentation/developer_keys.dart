import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_menu.dart';
import 'developer_format.dart';
import 'developer_parts.dart';
import '../../../core/utils/capitalized.dart';

class Keys extends Loaded {
  const Keys({super.key, required super.org});
  @override
  ConsumerState<Keys> createState() => _KeysState();
}

class _KeysState extends LoadedState<Keys> {
  @override
  Future<Json> fetch() async {
    final keys = await call('keys_list');
    var platforms = <Json>[];
    try {
      platforms = asJsonMaps((await call('platforms_list'))['platforms']);
    } catch (_) {
      // An older node, or a role that cannot see platforms: keys still show.
    }
    return {...keys, 'platforms': platforms};
  }

  List<Json> get _platforms => asJsonMaps(data['platforms']);

  String _platformName(dynamic id) {
    if ('${id ?? ''}'.isEmpty) return '';
    final p = _platforms.firstWhere((p) => p['id'] == id,
        orElse: () => {'name': context.l10n.aDeletedPlatform});
    return '${p['name']}';
  }

  /// Binds key [k] to one of the organization's platforms (or none).
  Future<void> _bind(Json k) async {
    final picked = await showAppDialog<String>(
      context: context,
      builder: (context) => SimpleDialog(
        title: Text(context.l10n.platformOf("${k['name']}")),
        children: [
          SimpleDialogOption(
              onPressed: () => Navigator.pop(context, ''),
              child: Text(context.l10n.none)),
          for (final p in _platforms)
            SimpleDialogOption(
                onPressed: () => Navigator.pop(context, '${p['id']}'),
                child: Text('${p['name']}  @${p['slug']}')),
        ],
      ),
    );
    if (picked == null) return;
    await change(() => call('key_update', {
          'id': k['id'],
          'input': {
            'name': k['name'],
            'permissions': k['permissions'],
            'limits': k['limits'],
            'platform': picked,
          },
        }));
  }

  Future<void> _create() async {
    final input = await showAppDialog<Json>(
        context: context, builder: (_) => _KeyDialog(platforms: _platforms));
    if (input == null) return;
    try {
      final r = await call('key_create', {'input': input});
      if (!mounted) return;
      await _showSecret(context, '${r['secret'] ?? ''}');
    } catch (e) {
      if (mounted) snack(context, '$e');
    }
    await reload();
  }

  @override
  Widget content(BuildContext context) {
    final keys = asJsonMaps(data['keys']);
    return ListView(padding: context.insets(const EdgeInsets.all(AppSpacing.md)), children: [
      DeveloperCard(
        title: context.l10n.apiKeys,
        trailing: FilledButton.icon(
            onPressed: _create,
            icon: Icon(AppIcons.plus, size: context.iconSize(18)),
            label: Text(context.l10n.newKey)),
        child: keys.isEmpty
            ? empty(context, context.l10n.noKeysYetMakeOneTo)
            : Column(children: [
                for (final k in keys)
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: Icon(k['status'] == 'active'
                        ? AppIcons.keyRound
                        : AppIcons.keyRound),
                    title: Text('${k['name']}'),
                    subtitle: Text([
                      '${k['prefix']}…${k['last4']} · ${k['status']}',
                      if (_platformName(k['platform']).isNotEmpty)
                        'on ${_platformName(k['platform'])}',
                      context.l10n.thisMonthRequestsLastUsed(usd(k['spentMonth']), count(k['requests']), developerDate(k['lastUsedAt'])),
                    ].join(' · ')),
                    trailing: AppPopupMenuButton<String>(
                      tooltip: context.l10n.keyOptions,
                      onSelected: (v) async {
                        if (v == 'platform') await _bind(k);
                        if (v == 'revoke' &&
                            await confirm(context, context.l10n.revoke2("${k['name']}"),
                                context.l10n.callsWithItStopWorkingAt,
                                action: context.l10n.revoke)) {
                          await change(() => call('key_revoke', {'id': k['id']}));
                        }
                        if (v == 'delete' &&
                            context.mounted &&
                            await confirm(context, context.l10n.delete("${k['name']}"),
                                context.l10n.itIsRemovedWithItsHistory,
                                action: context.l10n.delete2)) {
                          await change(() => call('key_delete', {'id': k['id']}));
                        }
                      },
                      itemBuilder: (_) => [
                        if (k['status'] == 'active' && _platforms.isNotEmpty)
                          PopupMenuItem(
                              value: 'platform', child: Text(context.l10n.platform2)),
                        if (k['status'] == 'active')
                          PopupMenuItem(
                              value: 'revoke', child: Text(context.l10n.revoke)),
                        PopupMenuItem(
                            value: 'delete', child: Text(context.l10n.delete2)),
                      ],
                    ),
                  ),
              ]),
      ),
    ]);
  }
}

Future<void> _showSecret(BuildContext context, String secret) =>
    showAppDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.keyRound),
        title: Text(context.l10n.copyYourKeyNow),
        content: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(context.l10n.itIsShownOnlyThisOnce2),
          SizedBox(height: context.space(12)),
          SelectableText(secret,
              style: TextStyle(fontFamily: 'monospace', fontSize: context.text.label)),
        ]),
        actions: [
          TextButton.icon(
              onPressed: () => Clipboard.setData(ClipboardData(text: secret)),
              icon: Icon(AppIcons.copy, size: context.iconSize(18)),
              label: Text(context.l10n.copy)),
          FilledButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.done)),
        ],
      ),
    );

class _KeyDialog extends StatefulWidget {
  const _KeyDialog({this.platforms = const []});

  /// The organization's platforms: the key may be bound to one.
  final List<Json> platforms;
  @override
  State<_KeyDialog> createState() => _KeyDialogState();
}

class _KeyDialogState extends State<_KeyDialog> {
  final _name = TextEditingController();
  final _cap = TextEditingController();
  final _rpm = TextEditingController();
  late String platform =
      widget.platforms.isEmpty ? '' : '${widget.platforms.first['id']}';
  final perms = <String, String>{
    'models': 'read',
    'chat': 'write',
    'computers': 'none',
    'files': 'none',
    'usage': 'read',
    'platform': 'write',
    // Asking the person's agents: off unless someone turns it on.
    'agents': 'none',
  };
  static const levels = {
    'models': ['none', 'read'],
    'chat': ['none', 'write'],
    'computers': ['none', 'read', 'write'],
    'files': ['none', 'read', 'write'],
    'usage': ['none', 'read'],
    'platform': ['none', 'read', 'write'],
    'agents': ['none', 'read', 'write'],
  };
  static const labels = {
    'models': 'Models',
    'chat': 'Model calls',
    'computers': 'Computers',
    'files': 'Files',
    'usage': 'Usage',
    'platform': 'Platform API',
    'agents': 'Agents',
  };

  @override
  void dispose() {
    _name.dispose();
    _cap.dispose();
    _rpm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
        title: Text(context.l10n.newApiKey),
        content: SizedBox(
          width: 460,
          child: SingleChildScrollView(
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                      controller: _name,
                      decoration: InputDecoration(
                          labelText: context.l10n.name,
                          hintText: context.l10n.productionServer,
                          border: const OutlineInputBorder())),
                  SizedBox(height: context.space(16)),
                  for (final e in levels.entries) ...[
                    AppChoiceField<String>(
                      label: labels[e.key]!,
                      value: perms[e.key],
                      onChanged: (v) => setState(() => perms[e.key] = v),
                      choices: [
                        for (final l in e.value)
                          AppChoice(l, capitalized(l)),
                      ],
                    ),
                    SizedBox(height: context.space(12)),
                  ],
                  if (widget.platforms.isNotEmpty) ...[
                    AppChoiceField<String>(
                      label: context.l10n.platform,
                      value: platform,
                      onChanged: (v) => setState(() => platform = v),
                      choices: [
                        AppChoice('', context.l10n.none),
                        for (final p in widget.platforms)
                          AppChoice('${p['id']}', '${p['name']}'),
                      ],
                    ),
                    SizedBox(height: context.space(12)),
                  ],
                  Row(children: [
                    Expanded(
                        child: TextField(
                            controller: _cap,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            decoration: InputDecoration(
                                labelText: context.l10n.monthlyCap2,
                                hintText: 'none',
                                border: const OutlineInputBorder()))),
                    SizedBox(width: context.space(12)),
                    Expanded(
                        child: TextField(
                            controller: _rpm,
                            keyboardType: TextInputType.number,
                            decoration: InputDecoration(
                                labelText: context.l10n.requestsAMinute,
                                hintText: 'default',
                                border: const OutlineInputBorder()))),
                  ]),
                ]),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(context.l10n.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, {
                    'name': _name.text.trim(),
                    'permissions': perms,
                    'limits': {
                      'monthlyCap': usdToLedger(
                          double.tryParse(_cap.text.trim()) ?? 0),
                      'rpm': int.tryParse(_rpm.text.trim()) ?? 0,
                      'models': <String>[],
                      'providers': <String>[],
                    },
                    if (platform.isNotEmpty) 'platform': platform,
                  }),
              child: Text(context.l10n.createKey)),
        ],
      );
}
