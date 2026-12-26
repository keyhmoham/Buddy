part of '../settings_screen.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _SettingsScreenBase extends State<SettingsScreen> {
  bool tradeConfirmations = true;

  bool priceAlerts = true;

  bool socialNotifications = false;

  bool biometrics = true;

  bool analytics = false;

  bool reducedMotion = false;

  bool compactNumbers = true;

  double textScale = 1;

  String currency = 'USD';

  String region = 'Global';

  String quietHours = '23:00–07:00';

  String mediaQuality = 'Automatic';

  String _cacheSize = '…';

  String _displayName = '';

  final _addMessenger = GlobalKey();

  _SettingsPane _pane = _SettingsPane.appearance;

  /// The page open on a phone; null shows the hub of rows.
  _SettingsPane? _mobilePane;

  /// Panels register here so pull-to-refresh reloads what is on screen.
  final _refresh = SettingsRefreshRegistry();

  Future<void> _loadPrefs();
  Future<void> _save(String key, Object? value);
  void _toggle(void Function(bool) setter, bool value, String key);
  void _choose(void Function(String) setter, String value, String key);
  Future<void> _confirmClearCache();
  Future<void> _openPage(_SettingsPane pane);
  Widget _buildDetail(BuildContext context, double side, _SettingsPane pane, {VoidCallback? onBack});
}
