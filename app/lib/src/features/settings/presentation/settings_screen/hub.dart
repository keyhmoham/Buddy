part of '../settings_screen.dart';

/// The list of the settings.
mixin _SettingsScreenHub on _SettingsScreenBase {
  /// "from 23 to 7" for the stored "23:00–07:00".
  String _quietText(BuildContext context) {
    final hours = RegExp(r'(\d+):00').allMatches(_chosen('quietHours', '23:00–07:00')).toList();
    if (hours.length != 2) return context.l10n.quietHoursOff;
    final from = int.parse(hours[0][1]!), to = int.parse(hours[1][1]!);
    return localDigits(context, inlineText(context, 'Quiet from $from to $to', 'آرام از $from تا $to'));
  }

  String _messengersText(BuildContext context) {
    final repo = ref.read(messengersProvider);
    final n = repo == null
        ? 0
        : [
            for (final p in {...repo.platforms, ...repo.devicePlatforms}) ...p.logins,
          ].length;
    if (n == 0) return context.l10n.whatsappTelegramSignalAndMore;
    return localDigits(
      context,
      inlineText(context, n == 1 ? '1 account connected' : '$n accounts connected', '$n حساب متصل'),
    );
  }

  Widget _hub(BuildContext context, double side, bool isAdmin) {
    final packs = ThemePackScope.maybeOf(context);
    final settings = AppSettingsScope.maybeOf(context);
    final pack = packs?.pack ?? DefaultThemePacks.defaultPack;
    // The pack in use may have been made before the language was known, and a
    // built-in one is named in the language of its making.
    final packName = DefaultThemePacks.all.firstWhere((p) => p.id == pack.id, orElse: () => pack).meta.name;
    final mode = switch (settings?.themeMode ?? ThemeMode.system) {
      ThemeMode.system => context.l10n.system,
      ThemeMode.light => context.l10n.light,
      ThemeMode.dark => context.l10n.dark,
    };
    void open(SettingsPane pane) => AppRoutes.current.go(context, AppPaths.setting(pane.name));

    Widget row(SettingsPane pane, String label, IconData icon, String subtitle) => QuietTile(
      icon: icon,
      label: label,
      subtitle: subtitle,
      selected: widget.selected == pane,
      onTap: () => open(pane),
    );

    Widget? group(String id) => switch (id) {
      FeatureSlots.settingsAccount => SettingsGroup(
        caption: context.l10n.account,
        children: [
          row(SettingsPane.account, context.l10n.accountSignIn, AppIcons.lock, context.l10n.emailPasswordAndIdentity),
          row(SettingsPane.wallet, context.l10n.wallet, AppIcons.wallet, context.l10n.balanceAndPayments),
          if (ref.read(messengersProvider) case final messengers?)
            RepoRow(
              repo: messengers,
              builder: (context) =>
                  row(SettingsPane.messengers, context.l10n.messengers, AppIcons.hub, _messengersText(context)),
            ),
        ],
      ),
      FeatureSlots.settingsPersonal => SettingsGroup(
        caption: context.l10n.personalise,
        children: [
          row(SettingsPane.appearance, context.l10n.appearance, AppIcons.palette, '$packName · $mode'),
          row(SettingsPane.notifications, context.l10n.notifications, AppIcons.bell, _quietText(context)),
        ],
      ),
      FeatureSlots.settingsAgents => SettingsGroup(
        caption: context.l10n.agents,
        children: [
          if (widget.onOpenAgents != null)
            QuietTile(
              icon: AppIcons.bot,
              label: inlineText(context, 'Your agents & apps', 'عامل‌ها و برنامه‌های شما'),
              subtitle: inlineText(context, 'Configure and control them', 'تنظیم و کنترل'),
              onTap: widget.onOpenAgents,
            ),
          row(
            SettingsPane.agents,
            context.l10n.agentsActions,
            AppIcons.bot,
            inlineText(context, 'Currency and region', 'واحد پول و منطقه'),
          ),
          if (widget.onOpenDeveloper != null)
            QuietTile(
              icon: AppIcons.code,
              label: context.l10n.developerApi,
              subtitle: inlineText(context, 'Keys and usage', 'کلیدها و مصرف'),
              onTap: widget.onOpenDeveloper,
            ),
          row(SettingsPane.connections, context.l10n.connections, AppIcons.link, context.l10n.servicesAppsAndWallets),
          row(SettingsPane.assistant, context.l10n.setup, AppIcons.listChecks, context.l10n.finishGettingStarted),
        ],
      ),
      FeatureSlots.settingsPrivacy => SettingsGroup(
        caption: context.l10n.privacyData,
        children: [
          row(
            SettingsPane.privacy,
            context.l10n.privacySecurity,
            AppIcons.shield,
            context.l10n.visibilityBiometricsAnalytics,
          ),
          row(SettingsPane.devices, context.l10n.devices, AppIcons.monitorSmartphone, context.l10n.whereYouAreSignedIn),
          row(
            SettingsPane.storage,
            context.l10n.storageData,
            AppIcons.database,
            localDigits(
              context,
              context.l10n.cacheMedia(_cacheSize, context.l10n.data(_chosen('mediaQuality', 'Automatic'))),
            ),
          ),
        ],
      ),
      FeatureSlots.settingsAbout => SettingsGroup(
        caption: 'Tooti',
        children: [
          row(SettingsPane.about, context.l10n.aboutTooti, AppIcons.info, context.l10n.pricingAndHowItWorks),
          if (isAdmin)
            QuietTile(
              icon: AppIcons.layoutDashboard,
              label: context.l10n.adminConsole,
              subtitle: context.l10n.peopleRoomsMoneyAndTheNode,
              onTap: () => unawaited(AppRoutes.current.open(context, AppPaths.admin())),
            ),
          ...widget.profileItems,
        ],
      ),
      _ => switch (themeIslandOf(context, id)) {
        final island? => SettingsGroup(
          children: [
            QuietTile(icon: island.iconData, label: island.title, onTap: () => openThemeIslandPage(context, island)),
          ],
        ),
        null => null,
      },
    };

    return ListView(
      key: const ValueKey('settings-hub'),
      padding: EdgeInsets.fromLTRB(side, widget.topInset, side, widget.bottomInset),
      children: [
        AccountCard(name: ref.watch(myPreferencesProvider).value?.name ?? '', onTap: () => open(SettingsPane.profile)),
        for (final id in settingsSectionsOf(context)) ?group(id),
        if (widget.onLogOut != null)
          SettingsGroup(
            children: [
              QuietTile(icon: AppIcons.logOut, label: context.l10n.logOut, danger: true, onTap: widget.onLogOut),
            ],
          ),
      ],
    );
  }
}
