part of '../settings_screen.dart';

// ---------------------------------------------------------------- panes

const _refreshable = {
  _SettingsPane.account,
  _SettingsPane.wallet,
  _SettingsPane.assistant,
  _SettingsPane.connections,
  _SettingsPane.notifications,
  _SettingsPane.privacy,
  _SettingsPane.devices,
};

/// The page of each part of the settings.
mixin _SettingsScreenPanes on _SettingsScreenBase {
  /// A page of the embedded hub opens on the app navigator (above the home
  /// tab bar), then the hub re-reads the preferences it summarises.
  @override
  Future<void> _openPage(_SettingsPane pane) async {
    final deps = widget.dependencies;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        // The admin row goes straight to the console, not to a page that
        // only holds its button.
        builder: (_) => pane == _SettingsPane.admin && deps != null
            ? PlaceAccent(ColorProps.admin, child: AdminScreen(dependencies: deps))
            : SettingsScreen._page(pane, dependencies: deps),
      ),
    );
    if (mounted) unawaited(_loadPrefs());
  }

  @override
  Widget _buildDetail(BuildContext context, double side, _SettingsPane pane, {VoidCallback? onBack}) => Scaffold(
    key: ValueKey('settings-${pane.name}'),
    backgroundColor: Colors.transparent,
    appBar: PageAppBar(
      flushIn: context,
      title: Text(_titleOf(pane)),
      leading: BackButton(
        onPressed: onBack ?? () => setState(() => _mobilePane = null),
      ),
      actions: [
        if (pane == _SettingsPane.messengers)
          goToAddMessenger(context, _addMessenger),
      ],
    ),
    // One scroll view of whole panes, so a page can go to a part of itself.
    body: RefreshIndicator(
      onRefresh: _refresh.refreshAll,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: EdgeInsets.fromLTRB(side, 0, side, context.space(AppSpacing.xxl)),
        child: _paneBody(pane, split: false),
      ),
    ),
  );

  /// The content of one settings pane, wrapped in the theme slot it belongs
  /// to. [split] is the wide layout, where the account card heads the
  /// account pane (a phone shows it on the hub instead).
  Widget _paneBody(_SettingsPane pane, {required bool split}) {
    final body = SettingsRefreshScope(
      registry: _refresh,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: _paneSections(pane, split: split),
      ),
    );
    final slot = switch (pane) {
      _SettingsPane.appearance => FeatureSlots.settingsAppearance,
      _SettingsPane.profile => FeatureSlots.settingsAccount,
      _SettingsPane.notifications => FeatureSlots.settingsNotifications,
      _SettingsPane.privacy ||
      _SettingsPane.devices ||
      _SettingsPane.storage ||
      _SettingsPane.about => FeatureSlots.settingsAdvanced,
      _ => null,
    };
    return slot == null ? body : ThemeSlotHost(slot: slot, child: body);
  }

  List<Widget> _paneSections(_SettingsPane pane, {required bool split}) {
    final deps = widget.dependencies;
    final settings = AppSettingsScope.of(context);
    final scheme = Theme.of(context).colorScheme;

    switch (pane) {
      case _SettingsPane.account:
        return [
          if (deps != null)
            AccountPanel(
              dependencies: deps,
              area: AccountArea.account,
              embedded: true,
            )
          else
            SettingsGroup(
              children: [
                SettingsEmpty(
                  icon: AppIcons.circleUserRound,
                  title: context.l10n.signedOut,
                  message: context.l10n.signInToManageYourAccount,
                ),
              ],
            ),
        ];

      case _SettingsPane.appearance:
        final textSize = _textSizes.keys.reduce(
          (a, b) => (a - textScale).abs() <= (b - textScale).abs() ? a : b,
        );
        final packs = ThemePackScope.maybeOf(context);
        final active = packs?.pack.id ?? DefaultThemePacks.defaultPackId;
        final pack = packs?.pack ?? DefaultThemePacks.defaultPack;
        final selected = pack.resolvePalette(
          paletteId: settings.paletteId,
          accent: settings.accent,
        );
        final more = inlineText(context, 'More', 'بیشتر');
        // The theme in use is always among the ones shown.
        final all = DefaultThemePacks.all;
        final shown = [
          ...all.where((p) => p.id == active),
          ...all.where((p) => p.id != active),
        ].take(3);
        final colours = pack.selectablePalettes;
        return [
          SectionTitle(context.l10n.languageTitle),
          SegmentedChoice<Locale?>(
            key: const ValueKey('language-picker'),
            choices: {
              null: context.l10n.system,
              for (final l in AppLocales.supported) l: AppLocales.autonym(l),
            },
            value: settings.locale,
            onChanged: settings.setLocale,
          ),
          SectionTitle(context.l10n.mode),
          SegmentedChoice<ThemeMode>(
            key: const ValueKey('theme-mode'),
            choices: {
              ThemeMode.system: context.l10n.system,
              ThemeMode.light: context.l10n.light,
              ThemeMode.dark: context.l10n.dark,
            },
            value: settings.themeMode,
            onChanged: settings.setThemeMode,
          ),
          SectionTitle(
            inlineText(context, 'Theme', 'پوسته'),
            more: more,
            onMore: deps == null ? null : () => showThemesPage(context, deps),
          ),
          Row(
            children: [
              for (final (i, p) in shown.indexed) ...[
                if (i > 0) SizedBox(width: context.space(8)),
                Expanded(
                  child: ThemeCard(
                    pack: p,
                    selected: p.id == active,
                    onTap: packs == null
                        ? null
                        : () {
                            packs.applyBuiltin(p.id);
                            settings.syncPaletteToPack(p);
                          },
                  ),
                ),
              ],
            ],
          ),
          SectionTitle(inlineText(context, 'Colour', 'رنگ')),
          GlassSurface(
            borderRadius: context.corners(AppShape.inner),
            child: Padding(
              padding: context.insets(const EdgeInsets.symmetric(horizontal: 14, vertical: 12)),
              // As many in a line as fit, each line in the same places.
              child: LayoutBuilder(
                builder: (context, box) {
                  final perLine = math.min(
                    colours.length,
                    ((box.maxWidth + 8) / 52).floor().clamp(1, 9),
                  );
                  return Wrap(
                spacing: perLine < 2
                    ? 0
                    : ((box.maxWidth - perLine * 44) / (perLine - 1) - .01),
                runSpacing: context.space(12),
                children: [
                  for (final option in colours)
                    AccentChoice(
                      color: option
                          .forBrightness(Theme.of(context).brightness)
                          .accent,
                      label: context.l10n.dataLoose(option.label),
                      selected: selected.id == option.id,
                      onTap: () => settings.setPalette(option),
                    ),
                ],
                  );
                },
              ),
            ),
          ),
          SectionTitle(context.l10n.textSize),
          SegmentedChoice<double>(
            key: const ValueKey('text-size'),
            choices: _textSizes,
            value: textSize,
            onChanged: (v) {
              setState(() => textScale = v);
              _save('textScale', v);
            },
          ),
          SettingsGroup(
            children: [
              QuietSwitchTile(
                icon: AppIcons.spark,
                label: context.l10n.reduceMotion,
                value: reducedMotion,
                onChanged: (v) =>
                    _toggle((x) => reducedMotion = x, v, 'reducedMotion'),
              ),
              QuietSwitchTile(
                icon: AppIcons.feed,
                label: context.l10n.compactNumbers,
                value: compactNumbers,
                onChanged: (v) =>
                    _toggle((x) => compactNumbers = x, v, 'compactNumbers'),
              ),
            ],
          ),
        ];

      case _SettingsPane.profile:
        if (deps == null) return const [];
        return [UserProfileSheet(dependencies: deps)];

      case _SettingsPane.wallet:
        if (deps == null) return const [];
        return [
          AccountPanel(
            dependencies: deps,
            area: AccountArea.wallet,
            embedded: true,
          ),
        ];

      case _SettingsPane.assistant:
        if (deps == null) return const [];
        return [SetupPanel(dependencies: deps, embedded: true)];

      case _SettingsPane.connections:
        if (deps == null) return const [];
        return [
          ConnectionsPanel(dependencies: deps, embedded: true),
          SettingsGroup(
            children: [
              LinkTile(
                icon: AppIcons.layoutGrid,
                label: context.l10n.connectedApps,
                subtitle: context.l10n.servicesAppsAndWallets,
              ),
            ],
          ),
        ];

      case _SettingsPane.messengers:
        final repo = deps?.messengers, api = deps?.messengerApi;
        if (repo == null || api == null) return const [];
        return [
          MessengersPanel(
            repo: repo,
            api: api,
            agents: deps?.agentApi,
            addKey: _addMessenger,
            onOpenChat: deps == null
                ? null
                : (chat) => AppRoutes.current.openChat(context, deps, summaryOfBridged(chat, imageUrl: api.mediaUrlNow(chat.avatar) ?? '')),
          ),
        ];

      case _SettingsPane.agents:
        return [
          SettingsGroup(
            caption: context.l10n.safety,
            footer: context.l10n.agentsAlwaysAskFirstWhenA,
            children: [
              QuietSwitchTile(
                icon: AppIcons.clipboardCheck,
                label: context.l10n.confirmSensitiveActions,
                subtitle: context.l10n.askBeforeAnAgentTakesA,
                value: tradeConfirmations,
                onChanged: (v) => _toggle(
                  (x) => tradeConfirmations = x,
                  v,
                  'tradeConfirmations',
                ),
              ),
            ],
          ),
          SettingsGroup(
            caption: context.l10n.defaults,
            children: [
              SettingsChoiceRow<String>(
                icon: AppIcons.banknote,
                label: context.l10n.currency,
                value: currency,
                choices: [
                  AppChoice('USD', context.l10n.usd),
                  AppChoice('EUR', context.l10n.eur),
                  AppChoice('GBP', context.l10n.gbp),
                  AppChoice('JPY', context.l10n.jpy),
                ],
                onChanged: (v) => _choose((x) => currency = x, v, 'currency'),
              ),
              SettingsChoiceRow<String>(
                icon: AppIcons.globe,
                label: context.l10n.region,
                value: region,
                choices: [
                  AppChoice('Global', context.l10n.global, icon: AppIcons.globe),
                  AppChoice('US', context.l10n.unitedStates),
                  AppChoice('EU', context.l10n.europe),
                  AppChoice('Asia', context.l10n.asia),
                  AppChoice('Other', context.l10n.other),
                ],
                onChanged: (v) => _choose((x) => region = x, v, 'region'),
              ),
            ],
          ),
          SettingsGroup(
            caption: context.l10n.limits,
            children: [
              LinkTile(
                icon: AppIcons.shield,
                label: context.l10n.agentLimits,
                subtitle: context.l10n.spendingCapsAndAllowedActionDefaults,
              ),
            ],
          ),
        ];

      case _SettingsPane.notifications:
        return [
          if (deps != null)
            NotifyPrefsPanel(dependencies: deps, embedded: true),
          SettingsGroup(
            caption: context.l10n.alerts,
            children: [
              QuietSwitchTile(
                icon: AppIcons.bellRing,
                label: context.l10n.agentAndWorkspaceAlerts,
                subtitle: context.l10n.updatesFromAgentsAndSharedWorkspaces,
                value: priceAlerts,
                onChanged: (v) =>
                    _toggle((x) => priceAlerts = x, v, 'priceAlerts'),
              ),
              QuietSwitchTile(
                icon: AppIcons.messagesSquare,
                label: context.l10n.socialAndRoomActivity,
                subtitle: context.l10n.repliesMentionsAndRoomMessages,
                value: socialNotifications,
                onChanged: (v) => _toggle(
                  (x) => socialNotifications = x,
                  v,
                  'socialNotifications',
                ),
              ),
            ],
          ),
          SettingsGroup(
            caption: context.l10n.doNotDisturb,
            footer: context.l10n.noNotificationsDuringTheseHours,
            children: [
              SettingsChoiceRow<String>(
                icon: AppIcons.moon,
                label: context.l10n.quietHours,
                value: quietHours,
                choices: [
                  AppChoice('Off', context.l10n.off),
                  const AppChoice('22:00–08:00', '22:00 – 08:00'),
                  const AppChoice('23:00–07:00', '23:00 – 07:00'),
                  const AppChoice('00:00–06:00', '00:00 – 06:00'),
                ],
                onChanged: (v) =>
                    _choose((x) => quietHours = x, v, 'quietHours'),
              ),
            ],
          ),
        ];

      case _SettingsPane.privacy:
        return [
          if (deps != null)
            PrivacySettingsPanel(dependencies: deps, embedded: true),
          SettingsGroup(
            caption: context.l10n.security,
            children: [
              QuietSwitchTile(
                icon: AppIcons.fingerprintPattern,
                label: context.l10n.biometricUnlock,
                subtitle: context.l10n.useFingerprintOrFaceToOpen,
                value: biometrics,
                onChanged: (v) =>
                    _toggle((x) => biometrics = x, v, 'biometrics'),
              ),
              LinkTile(
                icon: AppIcons.keyRound,
                label: context.l10n.passkeysAndTwoFactor,
              ),
            ],
          ),
          SettingsGroup(
            caption: context.l10n.yourData,
            children: [
              QuietSwitchTile(
                icon: AppIcons.chartNoAxesCombined,
                label: context.l10n.shareAnonymousAnalytics,
                subtitle: context.l10n.helpsImproveBuddyNeverIncludesYour,
                value: analytics,
                onChanged: (v) => _toggle((x) => analytics = x, v, 'analytics'),
              ),
              LinkTile(
                icon: AppIcons.download,
                label: context.l10n.exportYourData,
              ),
            ],
          ),
        ];

      case _SettingsPane.devices:
        if (deps == null) return const [];
        return [DevicesPanel(dependencies: deps, embedded: true)];

      case _SettingsPane.storage:
        return [
          SettingsGroup(
            caption: context.l10n.media,
            footer: context.l10n.appliesToPhotosAndVideosYou,
            children: [
              SettingsChoiceRow<String>(
                icon: AppIcons.image,
                label: context.l10n.uploadQuality,
                value: mediaQuality,
                choices: [
                  AppChoice(
                    'Automatic',
                    context.l10n.automatic,
                    icon: AppIcons.refreshCw,
                    hint: context.l10n.balancesQualityAndDataUse,
                  ),
                  AppChoice(
                    'Original',
                    context.l10n.original,
                    icon: AppIcons.image,
                    hint: context.l10n.fullSizeUsesTheMostData,
                  ),
                  AppChoice(
                    'Data saver',
                    context.l10n.dataSaver,
                    icon: AppIcons.gauge,
                    hint: context.l10n.smallerFilesFasterUploads,
                  ),
                ],
                onChanged: (v) =>
                    _choose((x) => mediaQuality = x, v, 'mediaQuality'),
              ),
            ],
          ),
          SettingsGroup(
            caption: context.l10n.onThisDevice,
            footer: context.l10n.clearsSavedDraftsAndCachedData,
            children: [
              LinkTile(
                icon: AppIcons.brushCleaning,
                label: context.l10n.clearLocalCache2,
                subtitle: context.l10n.uses(_cacheSize),
                onTap: _confirmClearCache,
              ),
            ],
          ),
        ];

      case _SettingsPane.about:
        final body = TextStyle(height: 1.5, color: scheme.onSurfaceVariant);
        return [
          SettingsCard(
            caption: context.l10n.pricing,
            child: Text(appL10n.data(pricingBlurb), style: body),
          ),
          SettingsCard(
            caption: context.l10n.howItWorks,
            child: Text(appL10n.data(howItWorksBlurb), style: body),
          ),
        ];

      case _SettingsPane.admin:
        if (deps == null || !deps.sessionController.isAdmin) return const [];
        return [
          SettingsGroup(
            footer: context.l10n.peopleRoomsMoneyAndTheNode2,
            children: [
              QuietTile(
                icon: AppIcons.layoutDashboard,
                label: context.l10n.openAdminConsole,
                onTap: () => Navigator.of(context).push(
                  MaterialPageRoute<void>(
                    builder: (_) => PlaceAccent(ColorProps.admin, child: AdminScreen(dependencies: deps)),
                  ),
                ),
              ),
            ],
          ),
        ];
    }
  }
}
