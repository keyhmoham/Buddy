import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/capitalized.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../shared/console/console_rows.dart';
import '../data/developer_reads.dart';
import 'developer_format.dart';
import 'developer_parts.dart';

class Keys extends DeveloperPage {
  const Keys({super.key, required super.org});
  @override
  ConsumerState<Keys> createState() => _KeysState();
}

class _KeysState extends DeveloperPageState<Keys> {
  @override
  DeveloperRead get read => developerKeysProvider(widget.org);

  List<Json> get _platforms => asJsonMaps(data['platforms']);

  String _platformName(dynamic id) {
    if ('${id ?? ''}'.isEmpty) return '';
    final p = _platforms.firstWhere((p) => p['id'] == id, orElse: () => {'name': context.l10n.aDeletedPlatform});
    return '${p['name']}';
  }

  /// Binds key [k] to one of the organization's platforms (or none).
  Future<void> _bind(Json k) async {
    final picked = await showSettingsChoice<String>(
      context,
      title: context.l10n.platformOf("${k['name']}"),
      value: '${k['platform'] ?? ''}',
      choices: [
        AppChoice('', context.l10n.none),
        for (final p in _platforms) AppChoice('${p['id']}', '${p['name']}', hint: '@${p['slug']}'),
      ],
    );
    if (picked == null) return;
    await change(
      () => call('key_update', {
        'id': k['id'],
        'input': {'name': k['name'], 'permissions': k['permissions'], 'limits': k['limits'], 'platform': picked},
      }),
    );
  }

  Future<void> _create() async {
    final input = await showAppForm<Json>(context, _KeyForm(platforms: _platforms), maxWidth: 460);
    if (input == null) return;
    try {
      final r = await call('key_create', {'input': input});
      if (!mounted) return;
      await _showSecret(context, '${r['secret'] ?? ''}');
    } catch (e) {
      say(errorText(e));
    }
    await reload();
  }

  Future<void> _revoke(Json k) async {
    if (await askFirst(
      context,
      title: context.l10n.revoke2("${k['name']}"),
      text: context.l10n.callsWithItStopWorkingAt,
      action: context.l10n.revoke,
      danger: true,
    )) {
      await change(() => call('key_revoke', {'id': k['id']}));
    }
  }

  Future<void> _delete(Json k) async {
    if (await askFirst(
      context,
      title: context.l10n.delete("${k['name']}"),
      text: context.l10n.itIsRemovedWithItsHistory,
      action: context.l10n.delete2,
      danger: true,
    )) {
      await change(() => call('key_delete', {'id': k['id']}));
    }
  }

  @override
  List<Widget> parts(BuildContext context) {
    final l10n = context.l10n;
    return [
      ConsoleList(
        title: l10n.developerYourKeys,
        trailing: PageActions([PageAction(l10n.newKey, AppIcons.plus, _create, main: true)]),
        empty: l10n.developerNoKeys,
        emptyText: l10n.developerFirstKeyHint,
        emptyIcon: AppIcons.keyRound,
        rows: [
          for (final k in asJsonMaps(data['keys']))
            ConsoleRow(
              leading: const IconTile(AppIcons.keyRound),
              title: '${k['name']}',
              status: '${k['status']}',
              subtitle: [
                '${k['prefix']}…${k['last4']}',
                if (_platformName(k['platform']) case final on when on.isNotEmpty) l10n.developerKeyOnPlatform(on),
                l10n.thisMonthRequestsLastUsed(
                  usd(k['spentMonth']),
                  count(k['requests']),
                  developerDate(k['lastUsedAt']),
                ),
              ].join(' · '),
              actions: [
                if (k['status'] == 'active' && _platforms.isNotEmpty)
                  RowAction(l10n.platform, AppIcons.layers, () => _bind(k)),
                if (k['status'] == 'active') RowAction(l10n.revoke, AppIcons.ban, () => _revoke(k), danger: true),
                RowAction(l10n.delete2, AppIcons.trash2, () => _delete(k), danger: true),
              ],
            ),
        ],
      ),
    ];
  }
}

Future<void> _showSecret(BuildContext context, String secret) => showNote(
  context,
  title: context.l10n.copyYourKeyNow,
  text: context.l10n.itIsShownOnlyThisOnce2,
  children: [CopyBox(secret)],
);

class _KeyForm extends StatefulWidget {
  const _KeyForm({this.platforms = const []});

  /// The organization's platforms: the key may be bound to one.
  final List<Json> platforms;
  @override
  State<_KeyForm> createState() => _KeyFormState();
}

class _KeyFormState extends State<_KeyForm> {
  final _name = TextEditingController();
  final _cap = TextEditingController();
  final _rpm = TextEditingController();
  late String platform = widget.platforms.isEmpty ? '' : '${widget.platforms.first['id']}';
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

  /// What a key can be let into, and how far.
  static const areas = [
    ('models', 'Models', AppIcons.brain, ['none', 'read']),
    ('chat', 'Model calls', AppIcons.chat, ['none', 'write']),
    ('computers', 'Computers', AppIcons.monitor, ['none', 'read', 'write']),
    ('files', 'Files', AppIcons.folder, ['none', 'read', 'write']),
    ('usage', 'Usage', AppIcons.chartBar, ['none', 'read']),
    ('platform', 'Platform API', AppIcons.layers, ['none', 'read', 'write']),
    ('agents', 'Agents', AppIcons.bot, ['none', 'read', 'write']),
  ];

  @override
  void dispose() {
    _name.dispose();
    _cap.dispose();
    _rpm.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.newApiKey,
    submit: context.l10n.createKey,
    onSubmit: () => Navigator.pop(context, {
      'name': _name.text.trim(),
      'permissions': perms,
      'limits': {
        'monthlyCap': usdToLedger(double.tryParse(_cap.text.trim()) ?? 0),
        'rpm': int.tryParse(_rpm.text.trim()) ?? 0,
        'models': <String>[],
        'providers': <String>[],
      },
      if (platform.isNotEmpty) 'platform': platform,
    }),
    children: [
      AppTextField(controller: _name, label: context.l10n.name, hint: context.l10n.productionServer),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AppFieldLabel(context.l10n.whatItMayDo),
          ListCard(
            children: [
              for (final (area, label, icon, levels) in areas)
                SettingsChoiceRow<String>(
                  icon: icon,
                  label: context.l10n.data(label),
                  value: perms[area]!,
                  onChanged: (v) => setState(() => perms[area] = v),
                  choices: [for (final l in levels) AppChoice(l, context.l10n.data(capitalized(l)))],
                ),
              if (widget.platforms.isNotEmpty)
                SettingsChoiceRow<String>(
                  icon: AppIcons.layers,
                  label: context.l10n.platform,
                  value: platform,
                  onChanged: (v) => setState(() => platform = v),
                  choices: [
                    AppChoice('', context.l10n.none),
                    for (final p in widget.platforms) AppChoice('${p['id']}', '${p['name']}'),
                  ],
                ),
            ],
          ),
        ],
      ),
      AppTextField(
        controller: _cap,
        label: context.l10n.monthlyCap2,
        hint: context.l10n.none,
        keyboard: const TextInputType.numberWithOptions(decimal: true),
      ),
      AppTextField(
        controller: _rpm,
        label: context.l10n.requestsAMinute,
        hint: context.l10n.asTheNodeAllows,
        keyboard: TextInputType.number,
      ),
    ],
  );
}
