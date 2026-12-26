part of '../settings_screen.dart';

String _readString(
  Map<String, dynamic> prefs,
  String key,
  String fallback,
) {
  final v = prefs[key];
  return v is String && v.isNotEmpty ? v : fallback;
}

Map<String, dynamic> _prefsOf(Map<String, dynamic> tree) {
  final profile = tree['profile'];
  if (profile is Map) {
    final prefs = profile['preferences'];
    if (prefs is Map) return prefs.cast<String, dynamic>();
  }
  return const {};
}

bool _readBool(Map<String, dynamic> prefs, String key, bool fallback) {
  final v = prefs[key];
  return v is bool ? v : fallback;
}

double _readNum(
  Map<String, dynamic> prefs,
  String key,
  double fallback,
) {
  final v = prefs[key];
  return v is num ? v.toDouble() : fallback;
}

Map<double, String> get _textSizes => <double, String>{
  .85: appL10n.small,
  1.0: appL10n.defaultLabel,
  1.15: appL10n.large,
  1.3: appL10n.largest,
};

/// Reads and keeps what the person chose.
mixin _SettingsScreenPreferences on _SettingsScreenBase {
  Future<void> _measureCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final size = prefs.getKeys().length * 64;
      if (!mounted) return;
      setState(() {
        _cacheSize = size >= 1048576
            ? '${(size / 1048576).toStringAsFixed(1)} MB'
            : size >= 1024
            ? '${(size / 1024).toStringAsFixed(0)} KB'
            : '$size B';
      });
    } catch (_) {}
  }

  Future<void> _clearCache() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      const sessionKey = 'buddy.session';
      final session = prefs.getString(sessionKey);
      // Appearance is a device preference kept in the same store. Clearing
      // drafts and other cached data leaves the chosen theme in place.
      final theme = prefs.getString(AppSettingsController.storageKey);
      await prefs.clear();
      if (session != null) {
        await prefs.setString(sessionKey, session);
      }
      if (theme != null) {
        await prefs.setString(AppSettingsController.storageKey, theme);
      }
      await _measureCache();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.localCacheCleared)));
    } catch (_) {}
  }

  @override
  Future<void> _loadPrefs() async {
    final deps = widget.dependencies;
    if (deps == null) return;
    try {
      final tree = await deps.service.fetchMyMetadata();
      final prefs = _prefsOf(tree);
      final profile = tree['profile'];
      if (!mounted) return;
      setState(() {
        _displayName = profile is Map ? '${profile['displayName'] ?? ''}'.trim() : '';
        tradeConfirmations = _readBool(
          prefs,
          'tradeConfirmations',
          tradeConfirmations,
        );
        priceAlerts = _readBool(prefs, 'priceAlerts', priceAlerts);
        socialNotifications = _readBool(
          prefs,
          'socialNotifications',
          socialNotifications,
        );
        biometrics = _readBool(prefs, 'biometrics', biometrics);
        analytics = _readBool(prefs, 'analytics', analytics);
        reducedMotion = _readBool(prefs, 'reducedMotion', reducedMotion);
        compactNumbers = _readBool(prefs, 'compactNumbers', compactNumbers);
        textScale = _readNum(prefs, 'textScale', textScale);
        currency = _readString(prefs, 'currency', currency);
        region = _readString(prefs, 'region', region);
        quietHours = _readString(prefs, 'quietHours', quietHours);
        mediaQuality = _readString(prefs, 'mediaQuality', mediaQuality);
      });
    } catch (_) {}
  }

  @override
  Future<void> _save(String key, Object? value) async {
    final deps = widget.dependencies;
    if (deps == null) return;
    try {
      await deps.service.updateMetadata([
        {'op': 'set', 'path': 'profile/preferences/$key', 'value': value},
      ]);
    } catch (_) {}
  }

  @override
  void _toggle(void Function(bool) setter, bool value, String key) {
    setState(() => setter(value));
    _save(key, value);
  }

  @override
  void _choose(void Function(String) setter, String value, String key) {
    setState(() => setter(value));
    unawaited(_save(key, value));
  }

  @override
  Future<void> _confirmClearCache() async {
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.brushCleaning,
      title: context.l10n.clearLocalCache,
      message:
          context.l10n.savedDraftsAndCachedDataOn,
      action: context.l10n.clearCache,
    );
    if (ok) await _clearCache();
  }
}
