part of '../settings_screen.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _SettingsScreenBase extends ConsumerState<SettingsScreen> {
  final _addMessenger = GlobalKey();

  _SettingsPane _pane = _SettingsPane.appearance;

  /// The page open on a phone; null shows the hub of rows.
  _SettingsPane? _mobilePane;

  /// Panels register here so pull-to-refresh reloads what is on screen.
  final _refresh = SettingsRefreshRegistry();

  T _chosen<T extends Object>(String key, T usual);
  Future<void> _choose(String key, Object value);

  /// How much this device keeps for the app, in words.
  String get _cacheSize => switch (ref.watch(deviceCacheProvider).value) {
    final size? => appDigits(formatBytes(size)),
    null => '…',
  };
  Future<void> _confirmClearCache();
  Future<void> _openPage(_SettingsPane pane);
  Widget _buildDetail(BuildContext context, double side, _SettingsPane pane);
}
