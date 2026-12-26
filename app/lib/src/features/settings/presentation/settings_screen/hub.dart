part of '../settings_screen.dart';

/// The first page of the settings.
mixin _SettingsScreenHub on _SettingsScreenBase {
  /// The hub with its page's title over it.
  Widget _hubPane(
    BuildContext context,
    double pad,
    bool isAdmin,
    Widget top, {
    bool split = false,
  }) => SafeArea(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(pad, context.metrics.barTop, pad, 0),
          child: top,
        ),
        Expanded(child: _buildHub(context, pad, isAdmin, split: split)),
      ],
    ),
  );

  /// Phone layout: a grouped hub of rows, each opening its own page. Back
  /// from a page returns to the hub before it leaves Settings.
  Widget _buildMobile(BuildContext context, double side, bool isAdmin) {
    final pane = _mobilePane;
    return PopScope(
      canPop: pane == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && pane != null) setState(() => _mobilePane = null);
      },
      child: Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        body: AnimatedSwitcher(
          duration: context.motion(220),
          switchInCurve: Curves.easeOutCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween(
                begin: const Offset(0, .02),
                end: Offset.zero,
              ).animate(animation),
              child: child,
            ),
          ),
          child: pane == null
              ? _buildHub(context, side, isAdmin)
              : _buildDetail(context, side, pane),
        ),
      ),
    );
  }

  /// "from 23 to 7" for the stored "23:00–07:00".
  String _quietText(BuildContext context) {
    final hours = RegExp(r'(\d+):00').allMatches(quietHours).toList();
    if (hours.length != 2) return context.l10n.quietHoursOff;
    final from = int.parse(hours[0][1]!), to = int.parse(hours[1][1]!);
    return localDigits(
      context,
      inlineText(context, 'Quiet from $from to $to', 'آرام از $from تا $to'),
    );
  }

  String _messengersText(BuildContext context) {
    final repo = widget.dependencies?.messengers;
    final n = repo == null
        ? 0
        : [
            for (final p in {...repo.platforms, ...repo.devicePlatforms})
              ...p.logins,
          ].length;
    if (n == 0) return context.l10n.whatsappTelegramSignalAndMore;
    return localDigits(
      context,
      inlineText(
        context,
        n == 1 ? '1 account connected' : '$n accounts connected',
        '$n حساب متصل',
      ),
    );
  }

  /// [split] keeps the rows' pages beside the hub and marks the open one.
  Widget _buildHub(
    BuildContext context,
    double side,
    bool isAdmin, {
    bool split = false,
  }) {
    final signedIn = widget.dependencies != null;
    final packs = ThemePackScope.maybeOf(context);
    final settings = AppSettingsScope.maybeOf(context);
    final pack = packs?.pack ?? DefaultThemePacks.defaultPack;
    // The pack in use may have been made before the language was known, and a
    // built-in one is named in the language of its making.
    final packName = DefaultThemePacks.all
        .firstWhere((p) => p.id == pack.id, orElse: () => pack)
        .meta
        .name;
    final mode = switch (settings?.themeMode ?? ThemeMode.system) {
      ThemeMode.system => context.l10n.system,
      ThemeMode.light => context.l10n.light,
      ThemeMode.dark => context.l10n.dark,
    };
    final embedded = widget.embedded;
    void open(_SettingsPane pane) => split
        ? setState(() => _pane = pane)
        : embedded
        ? unawaited(_openPage(pane))
        : setState(() => _mobilePane = pane);

    Widget row(
      _SettingsPane pane,
      String label,
      IconData icon,
      String subtitle,
    ) => QuietTile(
      icon: icon,
      label: label,
      subtitle: subtitle,
      selected: split && _pane == pane,
      onTap: () => open(pane),
    );

    Widget? group(String id) => switch (id) {
      FeatureSlots.settingsAccount => SettingsGroup(
        caption: context.l10n.account,
        children: [
          row(
            _SettingsPane.account,
            context.l10n.accountSignIn,
            AppIcons.lock,
            context.l10n.emailPasswordAndIdentity,
          ),
          if (signedIn)
            row(
              _SettingsPane.wallet,
              context.l10n.wallet,
              AppIcons.wallet,
              context.l10n.balanceAndPayments,
            ),
          if (widget.dependencies?.messengers case final messengers?)
            RepoRow(
              repo: messengers,
              builder: (context) => row(
                _SettingsPane.messengers,
                context.l10n.messengers,
                AppIcons.hub,
                _messengersText(context),
              ),
            ),
        ],
      ),
      FeatureSlots.settingsPersonal => SettingsGroup(
        caption: context.l10n.personalise,
        children: [
          row(
            _SettingsPane.appearance,
            context.l10n.appearance,
            AppIcons.palette,
            '$packName · $mode',
          ),
          row(
            _SettingsPane.notifications,
            context.l10n.notifications,
            AppIcons.bell,
            _quietText(context),
          ),
        ],
      ),
      FeatureSlots.settingsAgents => SettingsGroup(
        caption: context.l10n.agents,
        children: [
          row(
            _SettingsPane.agents,
            context.l10n.agentsActions,
            AppIcons.bot,
            inlineText(
              context,
              'Confirmations and limits',
              'تأییدها و محدودیت‌ها',
            ),
          ),
          if (embedded && signedIn && widget.onOpenDeveloper != null)
            QuietTile(
              icon: AppIcons.code,
              label: context.l10n.developerApi,
              subtitle: inlineText(
                context,
                'Keys and usage',
                'کلیدها و مصرف',
              ),
              onTap: widget.onOpenDeveloper,
            ),
          if (signedIn)
            row(
              _SettingsPane.connections,
              context.l10n.connections,
              AppIcons.link,
              context.l10n.servicesAppsAndWallets,
            ),
          if (signedIn)
            row(
              _SettingsPane.assistant,
              context.l10n.setup,
              AppIcons.listChecks,
              context.l10n.finishGettingStarted,
            ),
        ],
      ),
      FeatureSlots.settingsPrivacy => SettingsGroup(
        caption: context.l10n.privacyData,
        children: [
          row(
            _SettingsPane.privacy,
            context.l10n.privacySecurity,
            AppIcons.shield,
            context.l10n.visibilityBiometricsAnalytics,
          ),
          if (signedIn)
            row(
              _SettingsPane.devices,
              context.l10n.devices,
              AppIcons.monitorSmartphone,
              context.l10n.whereYouAreSignedIn,
            ),
          row(
            _SettingsPane.storage,
            context.l10n.storageData,
            AppIcons.database,
            localDigits(
              context,
              context.l10n.cacheMedia(
                _cacheSize,
                context.l10n.data(mediaQuality),
              ),
            ),
          ),
        ],
      ),
      FeatureSlots.settingsAbout => SettingsGroup(
        caption: 'Buddy',
        children: [
          row(
            _SettingsPane.about,
            context.l10n.aboutBuddy,
            AppIcons.info,
            context.l10n.pricingAndHowItWorks,
          ),
          if (isAdmin)
            row(
              _SettingsPane.admin,
              context.l10n.adminConsole,
              AppIcons.layoutDashboard,
              context.l10n.peopleRoomsMoneyAndTheNode,
            ),
          ...widget.profileItems,
        ],
      ),
      _ => switch (themeIslandOf(context, id)) {
        final island? => SettingsGroup(
          children: [
            QuietTile(
              icon: island.iconData,
              label: island.title,
              onTap: () => openThemeIslandPage(context, island),
            ),
          ],
        ),
        null => null,
      },
    };

    final list = ListView(
      key: const ValueKey('settings-hub'),
      padding: EdgeInsets.fromLTRB(
        side,
        embedded ? widget.topInset : 0,
        side,
        embedded ? widget.bottomInset : context.space(AppSpacing.xxl),
      ),
      children: [
        AccountCard(
          dependencies: widget.dependencies,
          name: _displayName,
          onTap: signedIn ? () => open(_SettingsPane.profile) : null,
        ),
        for (final id in settingsSectionsOf(context)) ?group(id),
        if (embedded && widget.onLogOut != null)
          SettingsGroup(
            children: [
              QuietTile(
                icon: AppIcons.logOut,
                label: context.l10n.logOut,
                danger: true,
                onTap: widget.onLogOut,
              ),
            ],
          ),
      ],
    );
    if (embedded) return list;
    return Scaffold(
      backgroundColor: Colors.transparent,
      appBar: PageAppBar(title: Text(context.l10n.settings)),
      body: list,
    );
  }
}
