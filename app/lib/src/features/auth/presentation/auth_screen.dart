import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/session_store.dart' show Session;
import '../../../core/platform/platform_mode.dart';
import '../../../data/services/federated_sign_in.dart';
import '../../../data/services/session.dart';
import '../../../design/customization/props/color_props.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/theme/app_settings.dart';
import '../../../design/theme/place_accent.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../design/widgets/sky_backdrop.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../shared/links/marketing_links.dart';
import '../../../shared/pet/decillion_look.dart';
import '../../../shared/widgets/app_brand.dart';
import '../../themes/data/session_theme_sync.dart';
import 'google_sign_in_button.dart';
import 'sso_sign_in.dart';
import 'verify_code_dialog.dart';
import '../../../domain/models/auth_config.dart';
import '../../../data/providers.dart';

/// Gates the whole app behind authentication. Shows the auth screen until a
/// session exists, then the main shell.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key, required this.child});
  final Widget child;

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _themeSyncedFor;

  @override
  void initState() {
    super.initState();
    ref.listenManual(sessionProvider, fireImmediately: true, (_, now) => _syncViewer(now));
  }

  void _syncViewer(SessionState now) {
    if (!now.ready) return;
    if (!now.isLoggedIn) {
      DecillionLook.clear();
      _themeSyncedFor = null;
      return;
    }
    if (_themeSyncedFor != now.accountId) {
      _themeSyncedFor = now.accountId;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        unawaited(_pullActiveTheme());
      });
    }
  }

  Future<void> _pullActiveTheme() async {
    if (!mounted) return;
    // Read scopes without registering an InheritedWidget dependency from
    // this async path (dependOnInheritedWidget outside build races rebuilds).
    final settings = context
        .getInheritedWidgetOfExactType<AppSettingsScope>()
        ?.notifier;
    final packs =
        context.getInheritedWidgetOfExactType<ThemePackScope>()?.notifier;
    if (settings == null || packs == null) {
      // Scopes not ready yet — allow a retry on the next session notify.
      _themeSyncedFor = null;
      return;
    }
    final sync = SessionThemeSync(
      service: ref.read(buddyServiceProvider),
      settings: settings,
      packs: packs,
    );
    await sync.syncFromServer();
  }

  @override
  Widget build(BuildContext context) {
    final (ready, loggedIn) = ref.watch(sessionProvider.select((s) => (s.ready, s.isLoggedIn)));
    if (!ready) return const Scaffold(body: SafeArea(child: SkeletonPage()));
    return loggedIn ? widget.child : const PlaceAccent(ColorProps.auth, child: AuthScreen());
  }
}

/// Login / register screen against the Buddy auth namespace.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key});

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController tabs;
  final handleController = TextEditingController();
  final emailController = TextEditingController();
  final accountController = TextEditingController();
  final passwordController = TextEditingController();
  final inviteController = TextEditingController();
  bool _obscure = true;

  /// How the node takes new people (`auth.config`): open, by invite code or
  /// closed, and whether a new account verifies its email before signing in.
  AuthConfig _config = const AuthConfig();

  bool get _creating => tabs.index == 1 && !_config.signupClosed;

  /// The invite code a sign-up (or a first Google / Apple sign-in) carries.
  String get _inviteCode =>
      _creating && _config.inviteOnly ? inviteController.text.trim() : '';
  bool _providersLoading = true;
  bool _googleEnabled = false;
  List<String> _ssoProviders = const [];
  bool _googleReady = false;
  bool _appleEnabled = false;
  StreamSubscription<String>? _googleTokens;
  StreamSubscription<Object>? _googleErrors;

  /// The platform this client signs people in to (null: main Buddy, or
  /// not loaded yet).
  PlatformInfo? _platform;

  @override
  void initState() {
    super.initState();
    if (PlatformMode.active) _loadPlatform();
    tabs = TabController(length: 2, vsync: this)
      ..addListener(() {
        if (!tabs.indexIsChanging && mounted) setState(() {});
      });
    _googleTokens = FederatedSignIn.instance.googleTokens.listen(_finishGoogle);
    _googleErrors = FederatedSignIn.instance.googleErrors.listen(
      _providerError,
    );
    _loadProviders();
    _loadSso();
  }

  Future<void> _loadPlatform() async {
    try {
      final info = await ref.read(buddyServiceProvider).platformInfo();
      if (mounted) setState(() => _platform = info);
    } catch (_) {
      // The slug's name stands in until the node answers.
    }
  }

  Future<void> _loadSso() async {
    // Enterprise single sign-on is main Buddy's; a platform has its own
    // accounts.
    if (PlatformMode.active) return;
    if (returnedFromSso) {
      try {
        await completeSso(context, Uri.base);
        return;
      } catch (e) {
        _snack(context.l10n.singleSignOnFailed(e));
      }
    }
    final providers = await ssoProviders(context);
    if (mounted) setState(() => _ssoProviders = providers);
  }

  void _snack(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _sso() async {
    final email = await _textDialog(
      title: context.l10n.continueWithSingleSignOn,
      label: context.l10n.workEmail,
    );
    if (email == null || email.trim().isEmpty || !mounted) return;
    try {
      await signInWithSso(context, email.trim());
    } catch (e) {
      _snack('$e');
    }
  }

  @override
  void dispose() {
    tabs.dispose();
    handleController.dispose();
    emailController.dispose();
    accountController.dispose();
    passwordController.dispose();
    inviteController.dispose();
    _googleTokens?.cancel();
    _googleErrors?.cancel();
    super.dispose();
  }

  SessionNotifier get _session => ref.read(sessionProvider.notifier);
  String? get _failure => ref.read(sessionProvider).error;

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final bool ok;
    if (!_creating) {
      ok = await _session.login(
        accountController.text.trim(),
        passwordController.text,
      );
      // A node that verifies emails refuses an account that has not been:
      // send the code and take it here.
      if (!ok && mounted && _needsVerification(_failure)) {
        final account = accountController.text.trim();
        await _verifyEmail(email: account.contains('@') ? account : null);
        return;
      }
    } else {
      if (_config.inviteOnly && inviteController.text.trim().isEmpty) {
        _snack(context.l10n.enterYourInviteCodeToCreate);
        return;
      }
      ok = await _session.register(
        handleController.text.trim(),
        emailController.text.trim().toLowerCase(),
        passwordController.text,
        inviteCode: _inviteCode,
        verifyFirst: _config.emailVerify,
      );
      if (ok && _config.emailVerify && mounted) {
        await _verifyEmail(email: emailController.text.trim().toLowerCase());
        return;
      }
    }
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_failure ?? context.l10n.authenticationFailed)),
      );
    }
  }

  static bool _needsVerification(String? error) {
    final e = (error ?? '').toLowerCase();
    return e.contains('verify your email') ||
        e.contains('email address before signing in');
  }

  Future<void> _loadProviders() async {
    try {
      final config = await ref.read(buddyServiceProvider).authConfig();
      if (mounted) {
        setState(() => _config = config);
        if (config.signupClosed) tabs.index = 0;
      }
      final google = config.google;
      final clientId = config.googleClientId;
      var googleReady = false;
      if (google && clientId.isNotEmpty) {
        await FederatedSignIn.instance.initializeGoogle(clientId);
        googleReady = true;
      }
      var apple = config.apple;
      if (apple) apple = await FederatedSignIn.instance.appleAvailable();
      if (!mounted) return;
      setState(() {
        _googleEnabled = google;
        _googleReady = googleReady;
        _appleEnabled = apple;
        _providersLoading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _providersLoading = false);
    }
  }

  Future<void> _finishGoogle(String token) async {
    final ok = await _session.oauth('google', token, inviteCode: _inviteCode);
    if (!ok && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_failure ?? context.l10n.signInFailed)),
      );
    }
  }

  void _providerError(Object error) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.googleSignInFailed(error))));
  }

  Future<void> _googleOAuth() async {
    try {
      await FederatedSignIn.instance.authenticateGoogle();
    } catch (error) {
      _providerError(error);
    }
  }

  Future<void> _appleOAuth() async {
    try {
      final token = await FederatedSignIn.instance.authenticateApple();
      final ok = await _session.oauth('apple', token, inviteCode: _inviteCode);
      if (!ok && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(_failure ?? context.l10n.signInFailed)),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.appleSignInFailed(error))));
      }
    }
  }

  Future<String?> _textDialog({
    required String title,
    required String label,
    bool obscure = false,
  }) async {
    final controller = TextEditingController();
    final value = await showAppDialog<String>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          obscureText: obscure,
          autofocus: true,
          decoration: InputDecoration(labelText: label),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, controller.text),
            child: Text(context.l10n.continueLabel2),
          ),
        ],
      ),
    );
    controller.dispose();
    return value;
  }

  Future<void> _forgotPassword() async {
    final email = await _textDialog(title: context.l10n.resetPassword, label: context.l10n.email);
    if (email == null || email.trim().isEmpty || !mounted) return;
    try {
      await ref.read(buddyServiceProvider).invokeAction(
        'auth',
        'password_forgot',
        body: {'email': email.trim(), ...PlatformMode.authField},
        anonymous: true,
      );
      if (!mounted) return;
      final code = await _textDialog(title: context.l10n.verificationCode, label: context.l10n.code);
      if (code == null || code.trim().isEmpty || !mounted) return;
      final password = await _textDialog(
        title: context.l10n.chooseANewPassword,
        label: context.l10n.newPassword,
        obscure: true,
      );
      if (password == null || password.isEmpty || !mounted) return;
      await ref.read(buddyServiceProvider).invokeAction(
        'auth',
        'password_reset',
        body: {
          'email': email.trim(),
          'code': code.trim(),
          'password': password,
          ...PlatformMode.authField,
        },
        anonymous: true,
      );
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(context.l10n.passwordUpdatedYouCanSignIn),
          ),
        );
    } catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(context.l10n.passwordResetFailed(error))),
        );
    }
  }

  /// Sends a verification code to [email] (asked for when not given) and
  /// takes it in a dialog that stays open on a wrong code and can ask for a
  /// new one; with the password typed, a verified account is signed in.
  Future<void> _verifyEmail({String? email}) async {
    email ??= emailController.text.trim().isNotEmpty
        ? emailController.text.trim()
        : await _textDialog(title: context.l10n.verifyEmail, label: context.l10n.email);
    email = email?.trim();
    if (email == null || email.isEmpty || !mounted) return;
    final address = email;
    final service = ref.read(buddyServiceProvider);
    String delivery;
    try {
      delivery = await service.sendVerification(address);
    } catch (error) {
      _snack(context.l10n.verificationFailed(error));
      return;
    }
    if (!mounted) return;
    Session? signedIn;
    final done = await showAppDialog<bool>(
      context: context,
      builder: (context) => VerifyCodeDialog(
        email: address,
        initialDelivery: delivery,
        resend: () => service.sendVerification(address),
        verify: (code) async {
          signedIn = await service.verifyEmail(
            email: address,
            code: code,
            password: passwordController.text,
          );
        },
      ),
    );
    if (done != true || !mounted) return;
    if (signedIn != null) {
      await _session.adopt(signedIn!);
    } else {
      // Verified, but no password to sign in with: continue on the sign-in tab.
      accountController.text = address;
      tabs.index = 0;
    }
    if (mounted) _snack(context.l10n.emailVerified);
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(sessionProvider.select((s) => s.busy));
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: SkyBackdrop(
        child: SafeArea(
          child: Center(
            child: SingleChildScrollView(
              padding: context.insets(const EdgeInsets.all(24)),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 420),
                child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const AppBrand(),
                      SizedBox(height: context.space(8)),
                      Text(
                        PlatformMode.active
                            ? (_platform?.name.isNotEmpty == true
                                  ? _platform!.name
                                  : PlatformMode.slug)
                            : 'Buddy',
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(
                              fontWeight: context.weight(700),
                              letterSpacing: -0.5,
                            ),
                      ),
                      SizedBox(height: context.space(4)),
                      Text(
                        PlatformMode.active
                            ? context.l10n.signInOrCreateYourAccount
                            : context.l10n.yourFederatedAgenticWorkspace,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                      SizedBox(height: context.space(28)),
                      _panel(context, busy),
                      SizedBox(height: context.space(12)),
                      if (!PlatformMode.active) const MarketingLinkRow(),
                      SizedBox(height: context.space(16)),
                      if (busy)
                        const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        ),
                    ],
                  ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, bool busy) {
    return SoftCard(
      elevated: true,
      padding: context.insets(const EdgeInsets.all(20)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // A node that takes no new people offers only signing in.
          if (!_config.signupClosed)
            SegmentedTabBar(
              controller: tabs,
              labels: [appL10n.data('Log in'), appL10n.data('Create account')],
              icons: const [AppIcons.logIn, AppIcons.userRoundPlus],
            ),
          SizedBox(height: context.space(20)),
          if (!_creating) ...[
            TextField(
              controller: accountController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.l10n.handleOrEmail,
                prefixIcon: const Icon(AppIcons.person),
              ),
            ),
            SizedBox(height: context.space(12)),
          ] else ...[
            TextField(
              controller: handleController,
              textInputAction: TextInputAction.next,
              decoration: InputDecoration(
                labelText: context.l10n.handle,
                prefixIcon: const Icon(AppIcons.at),
              ),
            ),
            SizedBox(height: context.space(12)),
            TextField(
              controller: emailController,
              textInputAction: TextInputAction.next,
              keyboardType: TextInputType.emailAddress,
              decoration: InputDecoration(
                labelText: context.l10n.email,
                prefixIcon: const Icon(AppIcons.mail),
              ),
            ),
            SizedBox(height: context.space(12)),
            if (_config.inviteOnly) ...[
              TextField(
                controller: inviteController,
                textInputAction: TextInputAction.next,
                decoration: InputDecoration(
                  labelText: context.l10n.inviteCode,
                  helperText: context.l10n.thisNodeTakesNewPeopleBy,
                  prefixIcon: const Icon(AppIcons.keyRound),
                ),
              ),
              SizedBox(height: context.space(12)),
            ],
          ],
          TextField(
            controller: passwordController,
            obscureText: _obscure,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(
              labelText: context.l10n.password,
              prefixIcon: const Icon(AppIcons.lock),
              suffixIcon: IconButton(
                icon: Icon(_obscure ? AppIcons.eyeOff : AppIcons.eye),
                onPressed: () => setState(() => _obscure = !_obscure),
              ),
            ),
          ),
          SizedBox(height: context.space(20)),
          SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              onPressed: busy ? null : _submit,
              child: Text(_creating ? context.l10n.createAccount : context.l10n.logIn),
            ),
          ),
          if (!_creating)
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _forgotPassword,
                child: Text(context.l10n.forgotPassword),
              ),
            )
          else
            Align(
              alignment: AlignmentDirectional.centerEnd,
              child: TextButton(
                onPressed: _verifyEmail,
                child: Text(context.l10n.verifyEmail),
              ),
            ),
          if (_providersLoading ||
              _googleEnabled ||
              _appleEnabled ||
              _ssoProviders.isNotEmpty) ...[
            SizedBox(height: context.space(8)),
            Row(
              children: [
                const Expanded(child: Divider()),
                Padding(
                  padding: context.insets(const EdgeInsets.symmetric(horizontal: 10)),
                  child: Text(inLanguage('OR', 'یا')),
                ),
                const Expanded(child: Divider()),
              ],
            ),
            SizedBox(height: context.space(10)),
            if (_providersLoading) ...[
              const SkeletonField(height: 48),
              SizedBox(height: context.space(10)),
              const SkeletonField(height: 48),
            ] else ...[
              if (_googleEnabled)
                SizedBox(
                  width: double.infinity,
                  child: buildGoogleSignInButton(
                    ready: _googleReady,
                    busy: busy,
                    onPressed: _googleOAuth,
                  ),
                ),
              if (_googleEnabled && _appleEnabled) SizedBox(height: context.space(10)),
              if (_appleEnabled)
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : _appleOAuth,
                    icon: const Icon(Icons.apple),
                    label: Text(context.l10n.continueWithApple),
                  ),
                ),
              if (_ssoProviders.isNotEmpty) ...[
                SizedBox(height: context.space(10)),
                SizedBox(
                  width: double.infinity,
                  height: 48,
                  child: OutlinedButton.icon(
                    onPressed: busy ? null : _sso,
                    icon: const Icon(AppIcons.building2),
                    label: Text(
                      _ssoProviders.length == 1
                          ? context.l10n.continueWith(_ssoProviders.first)
                          : context.l10n.continueWithSingleSignOn,
                    ),
                  ),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}

