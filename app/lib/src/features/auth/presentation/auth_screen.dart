import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/session_store.dart' show Session;
import '../../../core/platform/platform_mode.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../data/services/federated_sign_in.dart';
import '../../../data/services/session.dart';
import '../../../design/customization/theme_pack_controller.dart';
import '../../../design/layout/breakpoints.dart';
import '../../../design/theme/app_settings.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/segmented_tab_bar.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/auth_config.dart';
import '../../../shared/brand/app_brand.dart';
import '../../../shared/brand/tooti_splash.dart';
import '../../../shared/links/legal_links.dart';
import '../../../shared/links/marketing_links.dart';
import '../../themes/data/session_theme_sync.dart';
import '../data/sign_in_ways.dart';
import 'auth_card.dart';
import 'auth_scene.dart';
import 'google_sign_in_button.dart';
import 'sso_sign_in.dart';
import 'verify_code_form.dart';

/// Holds the app back until it is known who is signed in, and brings their
/// theme when someone is. Which page they get is the router's to say.
class AuthGate extends ConsumerStatefulWidget {
  const AuthGate({super.key, required this.signedIn, required this.child});
  final Widget child;

  /// Puts around the app what only a person who is signed in has: their calls,
  /// their music, their gadgets.
  final Widget Function(Widget app) signedIn;

  @override
  ConsumerState<AuthGate> createState() => _AuthGateState();
}

class _AuthGateState extends ConsumerState<AuthGate> {
  String? _themeSyncedFor;

  /// The app moves in and out of [AuthGate.signedIn] as it is.
  final _app = GlobalKey();

  @override
  void initState() {
    super.initState();
    ref.listenManual(sessionProvider, fireImmediately: true, (_, now) => _syncViewer(now));
  }

  void _syncViewer(SessionState now) {
    if (!now.ready) return;
    if (!now.isLoggedIn) {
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
    final settings = context.getInheritedWidgetOfExactType<AppSettingsScope>()?.notifier;
    final packs = context.getInheritedWidgetOfExactType<ThemePackScope>()?.notifier;
    if (settings == null || packs == null) {
      // Scopes not ready yet — allow a retry on the next session notify.
      _themeSyncedFor = null;
      return;
    }
    final sync = SessionThemeSync(service: ref.read(tootiServiceProvider), settings: settings, packs: packs);
    await sync.syncFromServer();
  }

  @override
  Widget build(BuildContext context) {
    final (ready, loggedIn) = ref.watch(sessionProvider.select((s) => (s.ready, s.isLoggedIn)));
    if (!ready) return const TootiSplash();
    final app = KeyedSubtree(key: _app, child: widget.child);
    return loggedIn ? widget.signedIn(app) : app;
  }
}

/// Login / register screen against the Tooti auth namespace.
class AuthScreen extends ConsumerStatefulWidget {
  const AuthScreen({super.key, this.creating = false, this.onCreating, this.back = '/', this.returned});

  /// It opens on making an account, not on signing in.
  final bool creating;

  /// The person turned to the other of the two.
  final ValueChanged<bool>? onCreating;

  /// Where in the app the person goes from here.
  final String back;

  /// The address a company's sign-in page sent the person back to.
  final Uri? returned;

  @override
  ConsumerState<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends ConsumerState<AuthScreen> with SingleTickerProviderStateMixin {
  late final TabController tabs;
  int _tab = 0;
  final handleController = TextEditingController();
  final emailController = TextEditingController();
  final accountController = TextEditingController();
  final passwordController = TextEditingController();
  final inviteController = TextEditingController();

  /// Where the person is writing, for the parrot.
  final _nameFocus = FocusNode(), _emailFocus = FocusNode(), _passwordFocus = FocusNode();

  /// The last try did not work, until something is changed.
  bool _failed = false;

  /// How the node takes new people (`auth.config`): open, by invite code or
  /// closed, and whether a new account verifies its email before signing in.
  AuthConfig get _config => ref.read(signInWaysProvider).value?.config ?? const AuthConfig();

  bool get _creating => tabs.index == 1 && !_config.signupClosed;

  /// The invite code a sign-up (or a first Google / Apple sign-in) carries.
  String get _inviteCode => _creating && _config.inviteOnly ? inviteController.text.trim() : '';
  StreamSubscription<String>? _googleTokens;
  StreamSubscription<Object>? _googleErrors;

  @override
  void initState() {
    super.initState();
    _tab = widget.creating ? 1 : 0;
    tabs = TabController(length: 2, initialIndex: _tab, vsync: this)
      ..addListener(() {
        if (tabs.index == _tab || !mounted) return;
        setState(() => _tab = tabs.index);
        if (widget.creating != (_tab == 1)) widget.onCreating?.call(_tab == 1);
      });
    for (final field in [accountController, handleController, emailController, passwordController]) {
      field.addListener(_forgetFailure);
    }
    _googleTokens = FederatedSignIn.instance.googleTokens.listen(_finishGoogle);
    _googleErrors = FederatedSignIn.instance.googleErrors.listen(_providerError);
    ref.listenManual(signInWaysProvider, (_, now) {
      if (now.value?.config.signupClosed ?? false) tabs.index = 0;
    });
    unawaited(_finishSso());
  }

  @override
  void didUpdateWidget(AuthScreen old) {
    super.didUpdateWidget(old);
    final index = widget.creating ? 1 : 0;
    if (old.creating != widget.creating && index != tabs.index) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) tabs.index = index;
      });
    }
  }

  void _forgetFailure() {
    if (_failed) setState(() => _failed = false);
  }

  /// Finishes a sign-in with a company that came back to this page.
  Future<void> _finishSso() async {
    final returned = widget.returned;
    if (PlatformMode.active || returned == null) return;
    try {
      await completeSso(context, returned);
    } catch (e) {
      say(appL10n.singleSignOnFailed(errorText(e)));
      // What the company said is good for one try.
      if (mounted) widget.onCreating?.call(false);
    }
  }

  Future<void> _sso() async {
    final email = await _askEmail(context.l10n.continueWithSingleSignOn, context.l10n.workEmail);
    if (email == null || !mounted) return;
    try {
      await signInWithSso(context, email, back: widget.back);
    } catch (e) {
      say(errorText(e));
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
    _nameFocus.dispose();
    _emailFocus.dispose();
    _passwordFocus.dispose();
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
      ok = await _session.login(accountController.text.trim(), passwordController.text);
      // A node that verifies emails refuses an account that has not been:
      // send the code and take it here.
      if (!ok && mounted && _needsVerification(_failure)) {
        final account = accountController.text.trim();
        await _verifyEmail(email: account.contains('@') ? account : null);
        return;
      }
    } else {
      if (_config.inviteOnly && inviteController.text.trim().isEmpty) {
        say(context.l10n.enterYourInviteCodeToCreate);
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
      setState(() => _failed = true);
      context.showMessage(_failure ?? context.l10n.authenticationFailed);
    }
  }

  static bool _needsVerification(String? error) {
    final e = (error ?? '').toLowerCase();
    return e.contains('verify your email') || e.contains('email address before signing in');
  }

  Future<void> _finishGoogle(String token) async {
    final ok = await _session.oauth('google', token, inviteCode: _inviteCode);
    if (!ok && mounted) {
      context.showMessage(_failure ?? context.l10n.signInFailed);
    }
  }

  void _providerError(Object error) {
    if (!mounted) return;
    context.showMessage(context.l10n.googleSignInFailed(errorText(error)));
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
        context.showMessage(_failure ?? context.l10n.signInFailed);
      }
    } catch (error) {
      if (mounted) {
        context.showMessage(context.l10n.appleSignInFailed(errorText(error)));
      }
    }
  }

  Future<String?> _askEmail(String title, String label) => askText(
    context,
    title: title,
    label: label,
    action: context.l10n.continueLabel2,
    keyboard: TextInputType.emailAddress,
  );

  Future<void> _forgotPassword() async {
    final email = await _askEmail(context.l10n.resetPassword, context.l10n.email);
    if (email == null || !mounted) return;
    try {
      await ref
          .read(tootiServiceProvider)
          .invokeAction('auth', 'password_forgot', body: {'email': email, ...PlatformMode.authField}, anonymous: true);
      if (!mounted) return;
      final typed = await askTexts(
        context,
        title: context.l10n.chooseANewPassword,
        text: context.l10n.weSentACodeTo(email),
        action: context.l10n.setNewPassword,
        fields: [
          AskField(
            context.l10n.verificationCode,
            keyboard: TextInputType.number,
            autofill: const [AutofillHints.oneTimeCode],
          ),
          AskField(
            context.l10n.newPassword,
            obscure: true,
            autofill: const [AutofillHints.newPassword],
            check: (text) => text.length < 8 ? context.l10n.useAtLeast8Characters : null,
          ),
        ],
      );
      if (typed == null || !mounted) return;
      await ref
          .read(tootiServiceProvider)
          .invokeAction(
            'auth',
            'password_reset',
            body: {'email': email, 'code': typed.first, 'password': typed.last, ...PlatformMode.authField},
            anonymous: true,
          );
      if (mounted) {
        context.showMessage(context.l10n.passwordUpdatedYouCanSignIn);
      }
    } catch (error) {
      if (mounted) {
        context.showMessage(context.l10n.passwordResetFailed(errorText(error)));
      }
    }
  }

  /// Sends a verification code to [email] (asked for when not given) and
  /// takes it in a dialog that stays open on a wrong code and can ask for a
  /// new one; with the password typed, a verified account is signed in.
  Future<void> _verifyEmail({String? email}) async {
    email ??= emailController.text.trim().isNotEmpty
        ? emailController.text.trim()
        : await _askEmail(context.l10n.verifyEmail, context.l10n.email);
    email = email?.trim();
    if (email == null || email.isEmpty || !mounted) return;
    final address = email;
    final service = ref.read(tootiServiceProvider);
    String delivery;
    try {
      delivery = await service.sendVerification(address);
    } catch (error) {
      say(appL10n.verificationFailed(errorText(error)));
      return;
    }
    if (!mounted) return;
    Session? signedIn;
    final done = await showAppForm<bool>(
      context,
      VerifyCodeForm(
        email: address,
        initialDelivery: delivery,
        resend: () => service.sendVerification(address),
        verify: (code) async {
          signedIn = await service.verifyEmail(email: address, code: code, password: passwordController.text);
        },
      ),
      maxWidth: 460,
    );
    if (done != true || !mounted) return;
    if (signedIn != null) {
      await _session.adopt(signedIn!);
    } else {
      // Verified, but no password to sign in with: continue on the sign-in tab.
      accountController.text = address;
      tabs.index = 0;
    }
    if (mounted) say(context.l10n.emailVerified);
  }

  @override
  Widget build(BuildContext context) {
    final busy = ref.watch(sessionProvider.select((s) => s.busy));
    // A platform has a name of its own; the slug stands in until the node answers.
    final platform = PlatformMode.active
        ? switch (ref.watch(platformInfoProvider).value?.name) {
            null || '' => PlatformMode.slug,
            final name => name,
          }
        : null;
    final text = PlatformMode.active ? context.l10n.signInOrCreateYourAccount : context.l10n.whatTootiIsFor;
    final name = _creating ? handleController : accountController;
    Widget withMoment(Widget Function(AuthMoment moment) build) => ListenableBuilder(
      listenable: Listenable.merge([name, _nameFocus, _emailFocus, _passwordFocus]),
      builder: (context, _) => build(
        AuthMoment(
          creating: _creating,
          name: name.text,
          secret: _passwordFocus.hasFocus,
          writing: _nameFocus.hasFocus || _emailFocus.hasFocus,
          busy: busy,
          failed: _failed,
        ),
      ),
    );
    return Scaffold(
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, box) {
            final wide = box.maxWidth >= Breakpoints.expanded && box.maxHeight >= 520;
            final low = box.maxHeight < 520;
            final form = Center(
              child: SingleChildScrollView(
                padding: context.insets(const EdgeInsets.all(16)),
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 440),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (!wide)
                        withMoment(
                          (moment) => AuthScene(moment: moment, title: platform ?? tootiName, text: text, low: low),
                        ),
                      _panel(context, busy, wide: wide, low: low),
                      if (!PlatformMode.active) ...[
                        SizedBox(height: context.space(8)),
                        const MarketingLinkRow(),
                        const LegalLinkRow(),
                      ],
                    ],
                  ),
                ),
              ),
            );
            if (!wide) return form;
            return Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  flex: 11,
                  child: Padding(
                    padding: context.insets(const EdgeInsets.all(16)),
                    child: withMoment(
                      (moment) =>
                          AuthPicture(moment: moment, title: platform, text: text, networks: !PlatformMode.active),
                    ),
                  ),
                ),
                Expanded(flex: 9, child: form),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _panel(BuildContext context, bool busy, {required bool wide, required bool low}) {
    final read = ref.watch(signInWaysProvider);
    final ways = read.value;
    final google = ways?.google ?? false, apple = ways?.apple ?? false;
    final companies = ref.watch(companySignInProvider).value ?? const [];
    return AuthCard(
      perch: wide ? null : AuthScene.perch(context, low: low),
      foot: low ? .7 : 1,
      child: AutofillGroup(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // A node that takes no new people offers only signing in.
            if (!_config.signupClosed) ...[
              SegmentedTabBar(
                controller: tabs,
                even: true,
                labels: [appL10n.data('Log in'), appL10n.data('Create account')],
              ),
              SizedBox(height: context.space(16)),
            ],
            if (!_creating) ...[
              AppTextField(
                controller: accountController,
                focusNode: _nameFocus,
                label: context.l10n.handleOrEmail,
                icon: AppIcons.person,
                autofill: const [AutofillHints.username],
                action: TextInputAction.next,
              ),
              SizedBox(height: context.space(12)),
            ] else ...[
              AppTextField(
                controller: handleController,
                focusNode: _nameFocus,
                label: context.l10n.handle,
                icon: AppIcons.at,
                action: TextInputAction.next,
                autofill: const [AutofillHints.newUsername],
              ),
              SizedBox(height: context.space(12)),
              AppTextField(
                controller: emailController,
                focusNode: _emailFocus,
                autofill: const [AutofillHints.email],
                label: context.l10n.email,
                icon: AppIcons.mail,
                action: TextInputAction.next,
                keyboard: TextInputType.emailAddress,
              ),
              SizedBox(height: context.space(12)),
              if (_config.inviteOnly) ...[
                AppTextField(
                  controller: inviteController,
                  label: context.l10n.inviteCode,
                  help: context.l10n.thisNodeTakesNewPeopleBy,
                  action: TextInputAction.next,
                ),
                SizedBox(height: context.space(12)),
              ],
            ],
            AppTextField(
              controller: passwordController,
              focusNode: _passwordFocus,
              label: context.l10n.password,
              icon: AppIcons.lock,
              obscure: true,
              autofill: [_creating ? AutofillHints.newPassword : AutofillHints.password],
              onSubmitted: (_) => _submit(),
            ),
            if (_creating)
              SizedBox(height: context.space(20))
            else
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(onPressed: _forgotPassword, child: Text(context.l10n.forgotPassword)),
              ),
            WideButton(
              label: _creating ? context.l10n.createAccount : context.l10n.logIn,
              busy: busy,
              onward: true,
              onPressed: _submit,
            ),
            if (_creating) ...[
              SizedBox(height: context.space(8)),
              TextButton(onPressed: _verifyEmail, child: Text(context.l10n.verifyEmail)),
            ] else
              SizedBox(height: context.space(8)),
            if (read.isLoading || google || apple || companies.isNotEmpty) ...[
              SizedBox(height: context.space(8)),
              Row(
                children: [
                  const Expanded(child: RowLine(inset: 0)),
                  Padding(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 10)),
                    child: Text(inLanguage('or', 'یا'), style: AppRow.subtitleStyle(context)),
                  ),
                  const Expanded(child: RowLine(inset: 0)),
                ],
              ),
              SizedBox(height: context.space(10)),
              if (read.isLoading) ...[
                const SkeletonField(height: 48),
                SizedBox(height: context.space(10)),
                const SkeletonField(height: 48),
              ] else ...[
                if (google)
                  SizedBox(
                    width: double.infinity,
                    child: buildGoogleSignInButton(ready: ways!.googleReady, busy: busy, onPressed: _googleOAuth),
                  ),
                if (google && apple) SizedBox(height: context.space(10)),
                if (apple)
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : _appleOAuth,
                      icon: const Icon(Icons.apple),
                      label: Text(context.l10n.continueWithApple),
                    ),
                  ),
                if (companies.isNotEmpty) ...[
                  SizedBox(height: context.space(10)),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: OutlinedButton.icon(
                      onPressed: busy ? null : _sso,
                      icon: const Icon(AppIcons.building2),
                      label: Text(
                        companies.length == 1
                            ? context.l10n.continueWith(companies.first)
                            : context.l10n.continueWithSingleSignOn,
                      ),
                    ),
                  ),
                ],
              ],
            ],
          ],
        ),
      ),
    );
  }
}
