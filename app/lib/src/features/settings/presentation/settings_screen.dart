import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../app_dependencies.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/layout/app_layout.dart';
import '../../../core/layout/breakpoints.dart';
import '../../../core/settings/app_settings.dart';
import '../../../core/theme/app_icons.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/theme/app_text.dart';
import '../../../core/theme/default_theme_packs.dart';
import '../../../core/theme/design_palette.dart';
import '../../../core/theme/shell_layout.dart';
import '../../../core/theme/theme_pack.dart';
import '../../../core/theme/theme_pack_controller.dart';
import '../../../core/theme/theme_surface.dart';
import '../../../shared/widgets/app_form.dart';
import '../../../shared/widgets/app_inputs.dart' show AppChoice;
import '../../../shared/widgets/app_inputs.dart';
import '../../../shared/widgets/avatar_face.dart';
import '../../../shared/widgets/design/page_parts.dart';
import '../../../shared/widgets/glass_surface.dart';
import '../../../shared/widgets/page_app_bar.dart';
import '../../../shared/widgets/segmented_tab_bar.dart';
import '../../../shared/widgets/settings_kit.dart';
import '../../../shared/widgets/sky_ui.dart';
import '../../../shared/widgets/theme_slot_host.dart';
import '../../../shared/widgets/user_profile_sheet.dart';
import '../../account/presentation/account_panel.dart';
import '../../admin/presentation/admin_screen.dart';
import '../../assistant/assistant.dart';
import '../../bridges/bridged_summary.dart';
import '../../bridges/connected_messengers_page.dart';
import '../../explore/explore_text.dart';
import '../../market/presentation/store_pages.dart';
import '../../marketing/marketing_links.dart';
import '../../messenger/presentation/chat_page.dart' show showChat;
import 'widgets/devices_panel.dart';
import 'widgets/notify_prefs_panel.dart';
import 'widgets/privacy_settings_panel.dart';

enum _SettingsPane {
  account,
  profile,
  appearance,
  wallet,
  assistant,
  connections,
  messengers,
  agents,
  notifications,
  privacy,
  devices,
  storage,
  about,
  admin,
}

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    super.key,
    this.dependencies,
    this.openMessengers = false,
    this.embedded = false,
    this.topInset = 0,
    this.bottomInset = 0,
    this.onOpenDeveloper,
    this.onLogOut,
    this.profileItems = const [],
  }) : _only = null;

  /// One settings page on its own (Back leaves it): what a row of the
  /// embedded hub opens.
  const SettingsScreen._page(
    this._only, {
    this.dependencies,
  }) : openMessengers = false,
       embedded = false,
       topInset = 0,
       bottomInset = 0,
       onOpenDeveloper = null,
       onLogOut = null,
       profileItems = const [];

  final AppDependencies? dependencies;

  /// The phone You tab: the settings hub (account card + sectioned rows,
  /// plus Developer API and Log out) with no app bar of its own. Rows open
  /// their page on the app navigator. [topInset]/[bottomInset] clear the
  /// floating bars of the home shell.
  final bool embedded;
  final double topInset;
  final double bottomInset;

  /// Developer API row of the embedded hub (the console is a deferred screen
  /// owned by the profile menu).
  final VoidCallback? onOpenDeveloper;

  /// Log out row of the embedded hub.
  final VoidCallback? onLogOut;

  /// Extra rows for the embedded hub (theme-declared profile pages).
  final List<Widget> profileItems;

  final _SettingsPane? _only;

  /// Opens straight on the Messengers page (connect / manage accounts).
  final bool openMessengers;
  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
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

  @override
  void initState() {
    super.initState();
    if (widget.openMessengers) {
      _pane = _SettingsPane.messengers;
      _mobilePane = _SettingsPane.messengers;
    }
    _loadPrefs();
    _measureCache();
  }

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

  static String _readString(
    Map<String, dynamic> prefs,
    String key,
    String fallback,
  ) {
    final v = prefs[key];
    return v is String && v.isNotEmpty ? v : fallback;
  }

  static Map<String, dynamic> _prefsOf(Map<String, dynamic> tree) {
    final profile = tree['profile'];
    if (profile is Map) {
      final prefs = profile['preferences'];
      if (prefs is Map) return prefs.cast<String, dynamic>();
    }
    return const {};
  }

  static bool _readBool(Map<String, dynamic> prefs, String key, bool fallback) {
    final v = prefs[key];
    return v is bool ? v : fallback;
  }

  static double _readNum(
    Map<String, dynamic> prefs,
    String key,
    double fallback,
  ) {
    final v = prefs[key];
    return v is num ? v.toDouble() : fallback;
  }

  Future<void> _save(String key, Object? value) async {
    final deps = widget.dependencies;
    if (deps == null) return;
    try {
      await deps.service.updateMetadata([
        {'op': 'set', 'path': 'profile/preferences/$key', 'value': value},
      ]);
    } catch (_) {}
  }

  void _toggle(void Function(bool) setter, bool value, String key) {
    setState(() => setter(value));
    _save(key, value);
  }

  void _choose(void Function(String) setter, String value, String key) {
    setState(() => setter(value));
    unawaited(_save(key, value));
  }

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

  static Map<double, String> get _textSizes => <double, String>{
    .85: appL10n.small,
    1.0: appL10n.defaultLabel,
    1.15: appL10n.large,
    1.3: appL10n.largest,
  };

  // ---------------------------------------------------------------- build

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final windowClass = AppWindowClass.fromWidth(width);
    // Below the large class, keep one centered column. Large and wider use
    // a section list beside the active section.
    final split = AppWindowScope.supportingPane(context);
    final side = split
        ? AppLayout.gutterWidth
        : math.max(windowClass.margin, (width - 840) / 2);
    final isAdmin = widget.dependencies?.sessionController.isAdmin ?? false;

    // Opened from a shortcut (the Connect messengers button) it is one page with a Back that leaves it, at any width:
    // the phone's page, not the whole Settings with its section list.
    final only = widget._only;
    if (only != null) {
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        body: LayoutBuilder(
          builder: (context, box) => _buildDetail(
            context,
            math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
            only,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    if (widget.embedded) {
      return LayoutBuilder(
        builder: (context, box) => _buildHub(
          context,
          math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
          isAdmin,
        ),
      );
    }
    if (widget.openMessengers) {
      return Scaffold(
        backgroundColor: context.surfaceColor(SurfaceRole.page),
        // Centered by the room it is given (a docked panel is narrower than the window), not by the window's width.
        body: LayoutBuilder(
          builder: (context, box) => _buildDetail(
            context,
            math.max(box.maxWidth < 600 ? 16.0 : windowClass.margin, (box.maxWidth - 840) / 2),
            _SettingsPane.messengers,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }

    if (!split) return _buildMobile(context, side, isAdmin);

    final page = Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      body: CustomScrollView(
        slivers: [
          SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                side,
                AppSpacing.lg,
                side,
                AppSpacing.md,
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _SettingsNav.labelOf(_pane),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (_pane == _SettingsPane.messengers)
                    goToAddMessenger(context, _addMessenger),
                  if (_refreshable.contains(_pane))
                    IconButton(
                      tooltip: context.l10n.refresh,
                      onPressed: _refresh.refreshAll,
                      icon: const Icon(AppIcons.refreshCw),
                    ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xl),
            sliver: SliverList.list(children: [_paneBody(_pane, split: true)]),
          ),
        ],
      ),
    );
    return Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      body: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: AppLayout.listPaneWidth,
            child: Material(
              color: context.surfaceColor(SurfaceRole.pane),
              child: _SettingsNav(
                selected: _pane,
                showSignedIn: widget.dependencies != null,
                showAdmin: isAdmin,
                onSelect: (pane) => setState(() => _pane = pane),
              ),
            ),
          ),
          const PaneDivider(),
          Expanded(child: page),
        ],
      ),
    );
  }

  // --------------------------------------------------------------- mobile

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
          duration: const Duration(milliseconds: 220),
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
      exploreText(context, 'Quiet from $from to $to', 'آرام از $from تا $to'),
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
      exploreText(
        context,
        n == 1 ? '1 account connected' : '$n accounts connected',
        '$n حساب متصل',
      ),
    );
  }

  Widget _buildHub(BuildContext context, double side, bool isAdmin) {
    final signedIn = widget.dependencies != null;
    final packs = ThemePackScope.maybeOf(context);
    final settings = AppSettingsScope.maybeOf(context);
    final packName = context.l10n.dataLoose((packs?.pack ?? DefaultThemePacks.defaultPack).meta.name);
    final mode = switch (settings?.themeMode ?? ThemeMode.system) {
      ThemeMode.system => context.l10n.system,
      ThemeMode.light => context.l10n.light,
      ThemeMode.dark => context.l10n.dark,
    };
    final embedded = widget.embedded;
    void open(_SettingsPane pane) => embedded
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
      onTap: () => open(pane),
    );

    final list = ListView(
      key: const ValueKey('settings-hub'),
      padding: EdgeInsets.fromLTRB(
        side,
        embedded ? widget.topInset : 0,
        side,
        embedded ? widget.bottomInset : AppSpacing.xxl,
      ),
      children: [
        _AccountCard(
          dependencies: widget.dependencies,
          name: _displayName,
          onTap: signedIn ? () => open(_SettingsPane.profile) : null,
        ),
        SettingsGroup(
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
              _RepoRow(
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
        SettingsGroup(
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
        SettingsGroup(
          caption: context.l10n.agents,
          children: [
            row(
              _SettingsPane.agents,
              context.l10n.agentsActions,
              AppIcons.bot,
              exploreText(
                context,
                'Confirmations and limits',
                'تأییدها و محدودیت‌ها',
              ),
            ),
            if (embedded && signedIn && widget.onOpenDeveloper != null)
              QuietTile(
                icon: AppIcons.code,
                label: context.l10n.developerApi,
                subtitle: exploreText(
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
        SettingsGroup(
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
        SettingsGroup(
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

  /// A page of the embedded hub opens on the app navigator (above the home
  /// tab bar), then the hub re-reads the preferences it summarises.
  Future<void> _openPage(_SettingsPane pane) async {
    final deps = widget.dependencies;
    await Navigator.of(context, rootNavigator: true).push(
      MaterialPageRoute<void>(
        // The admin row goes straight to the console, not to a page that
        // only holds its button.
        builder: (_) => pane == _SettingsPane.admin && deps != null
            ? AdminScreen(dependencies: deps)
            : SettingsScreen._page(pane, dependencies: deps),
      ),
    );
    if (mounted) unawaited(_loadPrefs());
  }

  Widget _buildDetail(BuildContext context, double side, _SettingsPane pane, {VoidCallback? onBack}) => Scaffold(
    key: ValueKey('settings-${pane.name}'),
    backgroundColor: Colors.transparent,
    appBar: PageAppBar(
      flush: true,
      title: Text(_SettingsNav.labelOf(pane)),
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
        padding: EdgeInsets.fromLTRB(side, 0, side, AppSpacing.xxl),
        child: _paneBody(pane, split: false),
      ),
    ),
  );

  // ---------------------------------------------------------------- panes

  static const _refreshable = {
    _SettingsPane.account,
    _SettingsPane.wallet,
    _SettingsPane.assistant,
    _SettingsPane.connections,
    _SettingsPane.notifications,
    _SettingsPane.privacy,
    _SettingsPane.devices,
  };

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
          if (split) ...[
            _AccountCard(
              dependencies: deps,
              name: _displayName,
              onTap: () => setState(() => _pane = _SettingsPane.profile),
            ),
          ],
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
        final more = exploreText(context, 'More', 'بیشتر');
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
            exploreText(context, 'Theme', 'پوسته'),
            more: more,
            onMore: deps == null ? null : () => showThemesPage(context, deps),
          ),
          Row(
            children: [
              for (final (i, p) in shown.indexed) ...[
                if (i > 0) const SizedBox(width: 8),
                Expanded(
                  child: _ThemeCard(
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
          SectionTitle(exploreText(context, 'Colour', 'رنگ')),
          GlassSurface(
            borderRadius: BorderRadius.circular(AppShape.inner),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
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
                runSpacing: 12,
                children: [
                  for (final option in colours)
                    _AccentChoice(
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
              _LinkTile(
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
                : (chat) => showChat(context, deps, summaryOfBridged(chat, imageUrl: api.mediaUrlNow(chat.avatar) ?? '')),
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
              _LinkTile(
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
              _LinkTile(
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
              _LinkTile(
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
              _LinkTile(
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
                    builder: (_) => AdminScreen(dependencies: deps),
                  ),
                ),
              ),
            ],
          ),
        ];
    }
  }
}

class _SettingsNav extends StatelessWidget {
  const _SettingsNav({
    required this.selected,
    required this.showSignedIn,
    required this.showAdmin,
    required this.onSelect,
  });

  final _SettingsPane selected;
  final bool showSignedIn;
  final bool showAdmin;
  final ValueChanged<_SettingsPane> onSelect;

  static List<({_SettingsPane pane, String label, IconData icon, bool signedIn})>
  get _items => <({_SettingsPane pane, String label, IconData icon, bool signedIn})>[
        (
          pane: _SettingsPane.account,
          label: appL10n.data('Account'),
          icon: AppIcons.circleUserRound,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.profile,
          label: appL10n.data('Profile'),
          icon: AppIcons.person,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.appearance,
          label: appL10n.data('Appearance'),
          icon: AppIcons.palette,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.wallet,
          label: appL10n.data('Wallet'),
          icon: AppIcons.wallet,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.assistant,
          label: appL10n.data('Setup'),
          icon: AppIcons.listChecks,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.connections,
          label: appL10n.data('Connections'),
          icon: AppIcons.hub,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.messengers,
          label: appL10n.data('Messengers'),
          icon: AppIcons.messagesSquare,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.agents,
          label: appL10n.data('Agents'),
          icon: AppIcons.bot,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.notifications,
          label: appL10n.data('Notifications'),
          icon: AppIcons.bell,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.privacy,
          label: appL10n.data('Privacy'),
          icon: AppIcons.lock,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.devices,
          label: appL10n.data('Devices'),
          icon: AppIcons.monitorSmartphone,
          signedIn: true,
        ),
        (
          pane: _SettingsPane.storage,
          label: appL10n.data('Storage'),
          icon: AppIcons.database,
          signedIn: false,
        ),
        (
          pane: _SettingsPane.about,
          label: appL10n.data('About'),
          icon: AppIcons.info,
          signedIn: false,
        ),
      ];

  /// The title a pane carries on its phone page.
  static String labelOf(_SettingsPane pane) => switch (pane) {
    _SettingsPane.account => appL10n.accountSignIn,
    _SettingsPane.agents => appL10n.agentsActions,
    _SettingsPane.privacy => appL10n.privacySecurity,
    _SettingsPane.storage => appL10n.storageData,
    _SettingsPane.about => appL10n.aboutBuddy,
    _SettingsPane.admin => appL10n.adminConsole,
    _ => _items.firstWhere((i) => i.pane == pane).label,
  };

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListView(
      padding: const EdgeInsets.fromLTRB(12, 20, 12, 24),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          child: Text(
            context.l10n.settings,
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        for (final item in _items)
          if (!item.signedIn || showSignedIn)
            ListTile(
              selected: selected == item.pane,
              selectedTileColor: scheme.secondaryContainer,
              shape: const StadiumBorder(),
              leading: Icon(item.icon),
              title: Text(item.label),
              onTap: () => onSelect(item.pane),
            ),
        if (showAdmin)
          ListTile(
            selected: selected == _SettingsPane.admin,
            selectedTileColor: scheme.secondaryContainer,
            shape: const StadiumBorder(),
            leading: const Icon(AppIcons.layoutDashboard),
            title: Text(context.l10n.admin),
            onTap: () => onSelect(_SettingsPane.admin),
          ),
      ],
    );
  }
}

/// Rebuilds a row with the messengers it counts.
class _RepoRow extends StatelessWidget implements SubtitledRow {
  const _RepoRow({required this.repo, required this.builder});
  final Listenable repo;
  final WidgetBuilder builder;

  /// Never empty: it only says the row has a second line.
  @override
  String get subtitle => ' ';

  @override
  Widget build(BuildContext context) =>
      ListenableBuilder(listenable: repo, builder: (context, _) => builder(context));
}

/// Who is signed in; a tap opens the profile, where the picture is changed.
class _AccountCard extends StatelessWidget {
  const _AccountCard({this.dependencies, this.name = '', this.onTap});
  final AppDependencies? dependencies;
  final String name;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final deps = dependencies;
    final session = deps?.sessionController.session;
    final handle = session?.handle ?? '';
    final shown = name.isNotEmpty ? name : handle;
    return ListCard(
      children: [
        AppRow(
          key: const ValueKey('you-account'),
          leading: AvatarFace(
            size: AppMetrics.avatar,
            borderRadius: BorderRadius.circular(16),
            backgroundColor: Colors.transparent,
            foregroundImage: deps?.service.avatarImage(
              deps.sessionController.avatar,
            ),
            child: LetterTile(shown),
          ),
          title: shown.isEmpty ? context.l10n.signedOut : shown,
          subtitle: handle.isEmpty
              ? null
              : Text(
                  '\u200E@$handle',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: AppRow.subtitleStyle(context),
                ),
          end: onTap == null ? null : const RowArrow(),
          onTap: onTap,
        ),
      ],
    );
  }
}

/// A row that opens a related screen. Without [onTap] it is not available
/// yet, and says so instead of doing nothing when tapped.
class _LinkTile extends StatelessWidget implements SubtitledRow {
  const _LinkTile({
    required this.icon,
    required this.label,
    this.subtitle,
    this.onTap,
  });
  final IconData icon;
  final String label;
  @override
  final String? subtitle;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => QuietTile(
    icon: icon,
    label: label,
    subtitle: subtitle,
    onTap: onTap,
    trailing: onTap == null
        ? SoftMetaChip(
            label: context.l10n.soon,
            accent: context.palette.secondary,
          )
        : null,
  );
}

/// A theme as a white card with a swatch of its colours; the one in use has an
/// edge.
class _ThemeCard extends StatelessWidget {
  const _ThemeCard({required this.pack, required this.selected, this.onTap});
  final ThemePack pack;
  final bool selected;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    return Semantics(
      button: true,
      selected: selected,
      child: Material(
        color: p.card,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShape.inner),
          side: BorderSide(color: selected ? p.accent : p.card, width: 2),
        ),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 8, 8, 10),
            child: Column(
              children: [
                Container(
                  height: 64,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(16),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: pack.meta.previewColors.length > 1
                          ? pack.meta.previewColors
                          : [p.soft, p.accent],
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  context.l10n.dataLoose(pack.meta.name),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.label,
                    height: 1.55,
                    fontWeight: FontWeight.w600,
                    color: p.ink,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _AccentChoice extends StatelessWidget {
  const _AccentChoice({
    required this.color,
    required this.selected,
    required this.onTap,
    required this.label,
  });
  final Color color;
  final bool selected;
  final VoidCallback onTap;
  final String label;

  @override
  Widget build(BuildContext context) => Tooltip(
    message: label,
    child: Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
          child: selected
              ? Icon(
                  AppIcons.check,
                  size: 20,
                  color: color.computeLuminance() > .45
                      ? Colors.black87
                      : Colors.white,
                )
              : null,
        ),
      ),
    ),
  );
}
