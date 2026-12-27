part of '../settings_screen.dart';

Map<double, String> get _textSizes => <double, String>{
  .85: appL10n.small,
  1.0: appL10n.defaultLabel,
  1.15: appL10n.large,
  1.3: appL10n.largest,
};

/// Shows and keeps what the person chose.
mixin _SettingsScreenPreferences on _SettingsScreenBase {
  /// The choice under [key], or [usual] while none was made.
  @override
  T _chosen<T extends Object>(String key, T usual) => switch (ref.watch(myPreferencesProvider).value?.chosen[key]) {
    final num n when usual is double => n.toDouble() as T,
    '' => usual,
    final T value => value,
    _ => usual,
  };

  @override
  Future<void> _choose(String key, Object value) async {
    try {
      await ref.read(myPreferencesProvider.notifier).choose(key, value);
    } catch (e) {
      say(appL10n.saveFailed(e));
    }
  }

  @override
  Future<void> _confirmClearCache() async {
    final ok = await confirmAppAction(
      context,
      icon: AppIcons.brushCleaning,
      title: context.l10n.clearLocalCache,
      message: context.l10n.savedDraftsAndCachedDataOn,
      action: context.l10n.clearCache,
    );
    if (!ok || !mounted) return;
    await ref.read(deviceCacheProvider.notifier).clear();
    say(appL10n.localCacheCleared);
  }
}
