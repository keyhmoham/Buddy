import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_inputs.dart' show AppChoice;
import '../../../../design/widgets/overlay_panels.dart';
import '../../../../design/widgets/panel_header.dart';
import '../../../../design/widgets/panel_scaffold.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../design/widgets/settings_kit.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_card.dart';
import '../../../../shared/app_dependencies.dart';

const _audiences = [
  ('everyone', 'Everyone'),
  ('contacts', 'Contacts'),
  ('nobody', 'Nobody'),
];

const _audienceChoices = [
  AppChoice('everyone', 'Everyone', icon: AppIcons.globe),
  AppChoice('contacts', 'Contacts only', icon: AppIcons.people),
  AppChoice('nobody', 'Nobody', icon: AppIcons.blocked),
];

const _fields = [
  ('messages', 'Who may message you', AppIcons.chat),
  ('calls_voice', 'Who may voice-call you', AppIcons.phone),
  ('calls_video', 'Who may video-call you', AppIcons.video),
  ('invites', 'Who may invite you', AppIcons.mail),
];

/// Who may message / call / invite the signed-in person.
Future<void> showPrivacySettings(
  BuildContext context,
  AppDependencies dependencies,
) => showFloatingPanel(
  context,
  PrivacySettingsPanel(dependencies: dependencies),
  maxWidth: 520,
);

class PrivacySettingsPanel extends StatefulWidget {
  const PrivacySettingsPanel({
    super.key,
    required this.dependencies,
    this.embedded = false,
  });
  final AppDependencies dependencies;

  /// Draw the choices in the settings page instead of a floating panel.
  final bool embedded;

  @override
  State<PrivacySettingsPanel> createState() => _PrivacySettingsPanelState();
}

class _PrivacySettingsPanelState extends State<PrivacySettingsPanel> {
  bool _loading = true;
  String? _error;
  final Map<String, String> _prefs = {
    for (final f in _fields) f.$1: 'everyone',
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final got = await widget.dependencies.service.privacyGet();
      if (!mounted) return;
      setState(() {
        for (final f in _fields) {
          final v = '${got[f.$1] ?? ''}';
          if (_audiences.any((a) => a.$1 == v)) _prefs[f.$1] = v;
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _set(String key, String value) async {
    final previous = _prefs[key];
    setState(() => _prefs[key] = value);
    try {
      await widget.dependencies.service.privacySet({key: value});
    } catch (e) {
      if (!mounted) return;
      setState(() => _prefs[key] = previous ?? 'everyone');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.couldNotSave2(e))));
    }
  }

  Widget _embeddedBody() => SettingsRefreshHook(
    onRefresh: _load,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null) SettingsError(_error!, onRetry: _load),
        SettingsGroup(
          caption: context.l10n.whoCanReachYou,
          footer: context.l10n.appliesToEveryoneWhoIsNot,
          children: _loading
              ? const [SettingsLoading()]
              : [
                  for (final f in _fields)
                    SettingsChoiceRow<String>(
                      icon: f.$3,
                      label: context.l10n.data(f.$2),
                      choices: _audienceChoices,
                      value: _prefs[f.$1]!,
                      onChanged: (v) => _set(f.$1, v),
                    ),
                ],
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _embeddedBody();
    final scheme = Theme.of(context).colorScheme;
    final body = _loading
        ? Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
            child: const Center(child: CircularProgressIndicator()),
          )
        : Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_error != null)
                Padding(
                  padding: context.insets(const EdgeInsets.only(bottom: 12)),
                  child: Text(_error!, style: TextStyle(color: scheme.error)),
                ),
              for (final f in _fields) ...[
                SoftCard(
                  padding: context.insets(const EdgeInsets.fromLTRB(4, 4, 4, 12)),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      QuietTile(
                        icon: f.$3,
                        label: context.l10n.data(f.$2),
                        trailing: const SizedBox.shrink(),
                      ),
                      Padding(
                        padding: context.insets(const EdgeInsets.fromLTRB(
                          AppSpacing.sm,
                          0,
                          AppSpacing.sm,
                          0,
                        )),
                        child: SegmentedChoice<String>(
                          choices: {
                            for (final a in _audiences)
                              a.$1: context.l10n.data(a.$2),
                          },
                          value: _prefs[f.$1]!,
                          onChanged: (v) => _set(f.$1, v),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: context.space(AppSpacing.md)),
              ],
            ],
          );
    return PanelScaffold(
      header: PanelHeader(
        title: context.l10n.privacy,
        subtitle: context.l10n.whoMayReachYou,
        icon: AppIcons.lock,
      ),
      body: _loading
          ? const SkeletonPage()
          : ListView(
              padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 28)),
              children: [body],
            ),
    );
  }
}
