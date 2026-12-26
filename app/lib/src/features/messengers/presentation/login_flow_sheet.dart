import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../domain/models/messenger.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/sky_ui.dart';
import 'login/embedded_login.dart';
import 'login/embedded_login_view.dart';
import 'login/login_tutorials.dart';
import 'login/phone_countries.dart';
import 'login/phone_field.dart';
import 'login/remote_window.dart';
import 'platform_traits.dart';

/// Connects an account of [platform]: the gateway hands over the bridge's own
/// login, one step at a time, and this draws each step. It never knows what a
/// network's login is like; it knows the few kinds of step there are (a form,
/// something to scan and wait on, a web page, done). Returns true once an
/// account was connected.
Future<bool> showLoginFlow(BuildContext context, MessengerApi api, MessengerPlatform platform, {LoginSignIn signIn = LoginSignIn.auto, bool local = false}) async {
  final done = await showAppForm<bool>(context, LoginFlowSheet(api: api, platform: platform, signIn: signIn, local: local));
  return done ?? false;
}

/// How a step that wants a web sign-in is done: on the network's own page (a web view, or the
/// node's browser where the app cannot read cookies), or only by pasting.
enum LoginSignIn { auto, pasteOnly }

class LoginFlowSheet extends StatefulWidget {
  const LoginFlowSheet({super.key, required this.api, required this.platform, this.signIn = LoginSignIn.auto, this.local = false});

  /// Connect the network's client on this device (a plugin), not through the node's bridge.
  final bool local;
  final LoginSignIn signIn;
  final MessengerApi api;
  final MessengerPlatform platform;

  @override
  State<LoginFlowSheet> createState() => _LoginFlowSheetState();
}

class _LoginFlowSheetState extends State<LoginFlowSheet> {
  LoginStep? _step;
  GatewayException? _error;
  bool _busy = false;
  int _generation = 0; // a step the person has left must not draw itself later
  bool _cancelSent = false;
  String? _inputProblem;
  bool _pasteInstead = false; // the person chose to paste instead of signing in on the page
  final _form = GlobalKey<FormState>();
  final Map<String, TextEditingController> _text = {};
  final Map<String, String> _choice = {};
  final Map<String, PhoneCountry> _country = {};

  @override
  void initState() {
    super.initState();
    if (widget.platform.flows.length == 1) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _start(widget.platform.flows.first));
    }
  }

  @override
  void dispose() {
    _generation++;
    for (final c in _text.values) {
      c.dispose();
    }
    _cancelLogin();
    super.dispose();
  }

  Future<void> _start(LoginFlow flow) async {
    await _run(() => widget.api.startLogin(widget.platform.id, flow.id, local: widget.local));
  }

  Future<void> _run(Future<LoginStep> Function() call) async {
    final g = ++_generation;
    setState(() {
      _busy = true;
      _error = null;
      _inputProblem = null;
    });
    try {
      final step = await call();
      if (!mounted || g != _generation) return;
      _enter(step);
    } on GatewayException catch (e) {
      if (!mounted || g != _generation) return;
      if (e.code == 'bad_input' && _step != null) {
        // Nothing reached the network: the person fixes what they pasted and sends it again.
        setState(() {
          _busy = false;
          _inputProblem = e.message;
        });
        return;
      }
      setState(() {
        _busy = false;
        _error = e;
        // A failed step ends the login (the gateway forgets it): start again from the beginning.
        _step = null;
      });
    }
  }

  void _enter(LoginStep step) {
    for (final c in _text.values) {
      c.dispose();
    }
    _text.clear();
    _choice.clear();
    _country.clear();
    _pasteInstead = false;
    for (final f in step.fields) {
      if (f.type == 'select') {
        _choice[f.id] = f.defaultValue.isNotEmpty ? f.defaultValue : (f.options.isEmpty ? '' : f.options.first.id);
      } else {
        _text[f.id] = TextEditingController(text: f.defaultValue);
        if (f.type == 'phone_number') _country[f.id] = defaultPhoneCountry;
      }
    }
    setState(() {
      _step = step;
      _busy = false;
    });
    if (step.done) {
      Navigator.of(context).maybePop(true);
    } else if (step.type == 'display_and_wait') {
      // Nothing to type: ask the bridge to say when it is over (it holds the call).
      unawaited(_run(() => widget.api.loginStep(step.processId, step.stepId, 'display_and_wait', const {})));
    }
  }

  Future<void> _submitForm() async {
    final step = _step;
    if (step == null || !(_form.currentState?.validate() ?? false)) return;
    final data = <String, dynamic>{
      for (final e in _text.entries)
        // Phone numbers go out whole: the chosen country's code plus the national number.
        if (_valueOf(e.key, e.value.text) case final v?) e.key: v,
      ..._choice,
    };
    await _run(() => widget.api.loginStep(step.processId, step.stepId, 'user_input', data));
  }

  String? _valueOf(String id, String typed) {
    final country = _country[id];
    if (country != null) return composePhone(country, typed);
    final t = typed.trim();
    return t.isEmpty ? null : t;
  }

  /// Tells the gateway to drop an unfinished login, once, however the sheet is left.
  void _cancelLogin() {
    final s = _step;
    if (_cancelSent || s == null || s.done) return;
    _cancelSent = true;
    unawaited(widget.api.cancelLogin(s.processId).catchError((Object _) {}));
  }

  void _cancel() {
    _generation++;
    _cancelLogin();
    Navigator.of(context).maybePop(false);
  }

  @override
  Widget build(BuildContext context) {
    final traits = PlatformTraits.of(widget.platform.id);
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    final step = _step;
    final lead = step != null && step.instructions.isNotEmpty ? step.instructions : traits.connectHint;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(24, compact ? 4 : 24, 24, 24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  PlatformBadge(platform: widget.platform.id, size: 48),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      EyebrowLabel(context.l10n.connect),
                      Text(widget.platform.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: AppText.title, height: 1.15, letterSpacing: -.4, fontWeight: FontWeight.w700)),
                    ]),
                  ),
                  IconButton(tooltip: context.l10n.cancel, onPressed: _cancel, icon: const Icon(AppIcons.close)),
                ]),
                if (lead.isNotEmpty && _error == null && step?.type != 'cookies') ...[
                  const SizedBox(height: 12),
                  Text(lead, style: TextStyle(fontSize: AppText.body, height: 1.4, color: scheme.onSurfaceVariant)),
                ],
                const SizedBox(height: 20),
                if (_error != null) _errorCard(context),
                if (_step == null && _error == null && widget.platform.flows.length > 1) _flowPicker(context),
                if (_step == null && _busy) const Padding(padding: EdgeInsets.all(24), child: Center(child: CircularProgressIndicator())),
                if (_step != null) ...[
                  // The paste screen of a cookies step has its own, longer guide (`CookiePaste`).
                  if (!(_step!.type == 'cookies' && (_pasteInstead || widget.signIn == LoginSignIn.pasteOnly)))
                    if (tutorialFor(widget.platform.id, widget.platform.name, _step!.stepId, _step!.type) case final t?)
                    Padding(padding: const EdgeInsets.only(bottom: 16), child: _TutorialCard(key: ValueKey('tutorial-${_step!.stepId}'), tutorial: t, open: _step!.type != 'cookies')),
                  ..._stepBody(context, _step!, traits),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }

  static IconData _flowIcon(LoginFlow f) {
    final id = f.id.toLowerCase();
    if (id.contains('qr')) return AppIcons.scanQrCode;
    if (id.contains('phone') || id.contains('sms')) return AppIcons.smartphone;
    if (id.contains('password') || id.contains('credential')) return AppIcons.rectangleEllipsis;
    if (id.contains('token') || id.contains('app') || id.contains('bot') || id.contains('api')) return AppIcons.keyRound;
    if (id.contains('email')) return AppIcons.at;
    return AppIcons.globe;
  }

  Widget _flowPicker(BuildContext context) => Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppFieldLabel(context.l10n.howDoYouWantToConnect),
        QuietList(children: [
          for (final f in widget.platform.flows)
            QuietTile(
              key: ValueKey('flow-${f.id}'),
              icon: _flowIcon(f),
              label: f.name.isEmpty ? f.id : f.name,
              subtitle: f.description.isEmpty ? null : f.description,
              onTap: _busy ? null : () => _start(f),
            ),
        ]),
      ]);

  Widget _errorCard(BuildContext context) {
    final e = _error!;
    final danger = AppColors.dangerOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: SoftCard(
        accent: danger,
        radius: AppShape.card,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(AppIcons.circleAlert, color: danger, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(e.message, style: const TextStyle(fontSize: AppText.body, height: 1.35, fontWeight: FontWeight.w600))),
          ]),
          if (e.source == 'bridge' && e.code.isNotEmpty)
            Padding(padding: const EdgeInsetsDirectional.only(start: 30, top: 4), child: Text(e.code, style: TextStyle(fontSize: AppText.small, color: scheme.onSurfaceVariant))),
          const SizedBox(height: 12),
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: FilledButton.tonal(
              onPressed: () => setState(() {
                _error = null;
                if (widget.platform.flows.length == 1) _start(widget.platform.flows.first);
              }),
              child: Text(context.l10n.tryAgain),
            ),
          ),
        ]),
      ),
    );
  }

  List<Widget> _stepBody(BuildContext context, LoginStep step, PlatformTraits traits) {
    final text = Theme.of(context).textTheme;
    switch (step.type) {
      case 'user_input':
        final client = _pasteInstead || widget.signIn == LoginSignIn.pasteOnly ? null : clientPlan(step);
        if (client != null) return [_signInOnPage(step, client, 'user_input')];
        return [
          if (clientPlan(step) != null && _pasteInstead)
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: TextButton(key: const ValueKey('login-use-page'), onPressed: () => setState(() => _pasteInstead = false), child: Text(context.l10n.signInOnThePageInstead)),
            ),
          Form(
            key: _form,
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (final f in step.fields) Padding(padding: const EdgeInsets.only(bottom: 18), child: _field(f)),
            ]),
          ),
          SizedBox(width: double.infinity, child: FilledButton(onPressed: _busy ? null : _submitForm, child: _busy ? const _Spinner() : Text(context.l10n.continueLabel2))),
        ];
      case 'display_and_wait':
        final d = step.display;
        return [
          if (d != null && d.kind == 'qr')
            Center(
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(AppShape.innerOf(context))),
                child: Padding(padding: const EdgeInsets.all(6), child: QrView(data: d.data)),
              ),
            ),
          if (d != null && d.kind == 'emoji')
            SoftCard(radius: AppShape.card, child: Center(child: Text(d.data, style: const TextStyle(fontSize: 56)))),
          if (d != null && d.kind == 'code')
            SoftCard(
              radius: AppShape.card,
              child: Row(children: [
                Expanded(child: SelectableText(d.data, textAlign: TextAlign.center, style: text.headlineMedium?.copyWith(fontFamily: 'monospace', letterSpacing: 4, fontWeight: FontWeight.w700))),
                IconButton(
                  tooltip: context.l10n.copyTheCode,
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: d.data));
                    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.codeCopied)));
                  },
                  icon: const Icon(AppIcons.copy),
                ),
              ]),
            ),
          const SizedBox(height: 20),
          const Center(child: _Waiting()),
        ];
      case 'complete':
        return [Center(child: Padding(padding: const EdgeInsets.all(16), child: Icon(AppIcons.circleCheck, size: 48, color: AppColors.successOf(context))))];
      case 'cookies':
        final plan = _pasteInstead || widget.signIn == LoginSignIn.pasteOnly ? const Embeddable.no('chosen') : embedPlan(step.cookies);
        if (plan.ok) return [_signInOnPage(step, plan.plan!, 'cookies')];
        return [
          _CookiesStep(
            key: ValueKey('cookies-${step.stepId}'),
            platformName: widget.platform.name,
            cookies: step.cookies,
            problem: _inputProblem,
            busy: _busy,
            onSubmit: (pasted) => _run(() => widget.api.loginStep(step.processId, step.stepId, 'cookies', const {}, paste: pasted)),
          ),
        ];
      default:
        return [_Unsupported(context.l10n.thisKindOfSignInStep(step.type))];
    }
  }

  /// The network's own sign-in page, one way or another: a web view on a phone, the node's
  /// browser (shown as a live window) where the app cannot read cookies. Paste stays one tap away.
  Widget _signInOnPage(LoginStep step, EmbedPlan plan, String type) {
    void onPaste() => setState(() => _pasteInstead = true);
    final name = widget.platform.name;
    if (embeddedLoginSupported && !plan.hidden) {
      final h = MediaQuery.sizeOf(context).height;
      return EmbeddedLoginView(
        key: ValueKey('embedded-${step.stepId}'),
        plan: plan,
        networkName: name,
        height: (h * 0.6).clamp(360, 720).toDouble(),
        onResult: (values) => _run(() => type == 'cookies'
            ? widget.api.loginStep(step.processId, step.stepId, 'cookies', const {}, paste: jsonEncode(values))
            : widget.api.loginStep(step.processId, step.stepId, 'user_input', values)),
        onCancel: _cancel,
        onPaste: onPaste,
      );
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      if (plan.hint.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(plan.hint, style: const TextStyle(fontSize: AppText.small))),
      RemoteWindow(
        key: ValueKey('remote-${step.stepId}'),
        networkName: name,
        open: (w, h) => widget.api.browserStart(step.processId, width: w, height: h),
        onDone: (session) => _run(() => widget.api.loginStep(step.processId, step.stepId, type, const {}, browser: session.session)),
        onCancel: _cancel,
        onPaste: onPaste,
      ),
    ]);
  }

  Widget _field(LoginField f) {
    final label = f.name.isEmpty ? f.id : f.name;
    final hint = f.description.isEmpty ? null : f.description;
    if (f.type == 'select') {
      return AppChoiceField<String>(
        label: label,
        hint: hint,
        value: _choice[f.id],
        choices: [for (final o in f.options) AppChoice(o.id, o.name.isEmpty ? o.id : o.name)],
        onChanged: (v) => setState(() => _choice[f.id] = v),
      );
    }
    final keyboard = switch (f.type) {
      'phone_number' => TextInputType.phone,
      'email' => TextInputType.emailAddress,
      '2fa_code' => TextInputType.number,
      'url' || 'domain' => TextInputType.url,
      // A numeric code such as X Chat's four-digit PIN (the bridge's pattern says so).
      _ when RegExp(r'^\^?\[0-9\]').hasMatch(f.pattern) => TextInputType.number,
      _ => TextInputType.text,
    };
    if (_country.containsKey(f.id)) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        AppFieldLabel(label, hint: hint),
        PhoneNumberField(
          controller: _text[f.id]!,
          country: _country[f.id]!,
          onCountry: (c) => setState(() => _country[f.id] = c),
          placeholder: f.placeholder.startsWith('+') || f.placeholder.isEmpty ? null : f.placeholder,
          validator: (v) {
            final phone = composePhone(_country[f.id]!, v ?? '');
            if (phone == null) {
              if ((v ?? '').trim().isNotEmpty) return context.l10n.notInTheExpectedFormat;
              return f.optional ? null : context.l10n.requiredLabel;
            }
            if (f.pattern.isNotEmpty) {
              try {
                if (!RegExp(f.pattern).hasMatch(phone)) return context.l10n.notInTheExpectedFormat;
              } catch (_) {}
            }
            return null;
          },
        ),
      ]);
    }
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AppFieldLabel(label, hint: hint),
      TextFormField(
        controller: _text[f.id],
        keyboardType: keyboard,
        obscureText: f.secret,
        autocorrect: false,
        enableSuggestions: false,
        decoration: InputDecoration(hintText: f.placeholder.isEmpty ? null : f.placeholder),
        validator: (v) {
          final value = (v ?? '').trim();
          if (value.isEmpty) return f.optional ? null : context.l10n.requiredLabel;
          if (f.pattern.isNotEmpty) {
            try {
              if (!RegExp(f.pattern).hasMatch(value)) return context.l10n.notInTheExpectedFormat;
            } catch (_) {
              // A pattern Dart cannot read is the bridge's to enforce.
            }
          }
          return null;
        },
      ),
    ]);
  }
}

/// How to do the step in front of the person, in numbered lines; folds away once it is known.
class _TutorialCard extends StatefulWidget {
  const _TutorialCard({super.key, required this.tutorial, this.open = true});
  final LoginTutorial tutorial;

  /// Whether it starts unfolded (a sign-in window explains itself, so there it starts folded).
  final bool open;
  @override
  State<_TutorialCard> createState() => _TutorialCardState();
}

class _TutorialCardState extends State<_TutorialCard> {
  late bool _open = widget.open;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final t = widget.tutorial;
    return Container(
      decoration: BoxDecoration(color: scheme.surfaceContainerHigh, borderRadius: BorderRadius.circular(16)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        InkWell(
          key: const ValueKey('tutorial-toggle'),
          borderRadius: BorderRadius.circular(16),
          onTap: () => setState(() => _open = !_open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
            child: Row(children: [
              Icon(AppIcons.circleQuestionMark, size: 20, color: scheme.primary),
              const SizedBox(width: 10),
              Expanded(child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: AppText.body))),
              Icon(_open ? AppIcons.chevronUp : AppIcons.chevronDown, color: scheme.onSurfaceVariant),
            ]),
          ),
        ),
        if (_open)
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              for (var i = 0; i < t.steps.length; i++)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    SizedBox(width: 22, child: Text('${i + 1}.', style: TextStyle(color: scheme.primary, fontWeight: FontWeight.w600))),
                    Expanded(child: Text(t.steps[i], style: const TextStyle(fontSize: AppText.label, height: 1.4))),
                  ]),
                ),
              if (t.note != null) Text(t.note!, style: TextStyle(fontSize: AppText.label, height: 1.4, color: scheme.onSurfaceVariant)),
            ]),
          ),
      ]),
    );
  }
}

class _Spinner extends StatelessWidget {
  const _Spinner();
  @override
  Widget build(BuildContext context) => const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
}

class _Waiting extends StatelessWidget {
  const _Waiting();
  @override
  Widget build(BuildContext context) => Row(mainAxisSize: MainAxisSize.min, children: [
        const _Spinner(),
        const SizedBox(width: 10),
        Text(context.l10n.waitingForYou, style: TextStyle(color: Theme.of(context).colorScheme.onSurfaceVariant)),
      ]);
}

class _Unsupported extends StatelessWidget {
  const _Unsupported(this.message);
  final String message;
  @override
  Widget build(BuildContext context) => SoftCard(
        radius: AppShape.card,
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(AppIcons.info, color: Theme.of(context).colorScheme.onSurfaceVariant),
          const SizedBox(width: 10),
          Expanded(child: Text(message, style: const TextStyle(fontSize: AppText.label, height: 1.4))),
        ]),
      );
}

/// A network that signs in on its own web page. A web page cannot read another
/// site's cookies, so the person signs in on that site and pastes what the
/// browser shows for the request (the same thing mautrix's own login accepts).
class _CookiesStep extends StatefulWidget {
  const _CookiesStep({super.key, required this.platformName, required this.cookies, required this.problem, required this.busy, required this.onSubmit});
  final String platformName;
  final LoginCookies? cookies;
  final String? problem;
  final bool busy;
  final void Function(String pasted) onSubmit;

  @override
  State<_CookiesStep> createState() => _CookiesStepState();
}

class _CookiesStepState extends State<_CookiesStep> {
  final _paste = TextEditingController();

  @override
  void dispose() {
    _paste.dispose();
    super.dispose();
  }

  Future<void> _open(String url) async {
    final ok = await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
    if (!ok && mounted) {
      await Clipboard.setData(ClipboardData(text: url));
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.theAddressWasCopiedOpenIt)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = widget.cookies;
    final text = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    if (c == null) return _Unsupported(context.l10n.thisSignInStepDidNot);
    final needed = [for (final f in c.fields) if (f.required) f.id];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(context.l10n.signsInOnItsOwnWeb(widget.platformName), style: text.bodyMedium),
      const SizedBox(height: 10),
      _num('1', appL10n.data('Open this page in a private (incognito) window and sign in.')),
      Row(children: [
        FilledButton.tonalIcon(
          key: const ValueKey('open-signin-page'),
          onPressed: () => _open(c.url),
          icon: const Icon(AppIcons.externalLink, size: 18),
          label: Text(context.l10n.openTheSignInPage),
        ),
        const SizedBox(width: 8),
        IconButton(
          tooltip: context.l10n.copyTheAddress,
          onPressed: () async {
            await Clipboard.setData(ClipboardData(text: c.url));
            if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.addressCopied)));
          },
          icon: const Icon(AppIcons.copy),
        ),
      ]),
      const SizedBox(height: 8),
      _num('2', appL10n.data('Open the browser\'s developer tools (F12), go to Network and reload the page. Right-click the request for the page you signed in to, then Copy → Copy as cURL (bash).')),
      _num('3', inLanguage(
        'Paste it below. A JSON object with ${needed.isEmpty ? 'the values' : needed.join(', ')} works too.',
        'آن را پایین بچسبانید. یک شیء JSON با ${needed.isEmpty ? 'مقدارها' : needed.join('، ')} هم پذیرفته است.',
      )),
      if (c.jsRequired)
        Padding(
          padding: const EdgeInsets.only(top: 8),
          child: Text(context.l10n.thisNetworkAlsoNeedsAScript, style: TextStyle(color: scheme.error)),
        ),
      const SizedBox(height: 10),
      TextField(
        key: const ValueKey('cookie-paste'),
        controller: _paste,
        minLines: 3,
        maxLines: 6,
        autocorrect: false,
        enableSuggestions: false,
        style: const TextStyle(fontFamily: 'monospace', fontSize: AppText.small),
        decoration: InputDecoration(
          border: const OutlineInputBorder(),
          hintText: context.l10n.curlHttpsHCookie,
          errorText: widget.problem,
          errorMaxLines: 4,
        ),
      ),
      const SizedBox(height: 6),
      Text(context.l10n.whatYouPasteIsSentTo, style: text.bodySmall?.copyWith(color: scheme.onSurfaceVariant)),
      const SizedBox(height: 10),
      FilledButton(
        key: const ValueKey('cookie-submit'),
        onPressed: widget.busy ? null : () => widget.onSubmit(_paste.text),
        child: widget.busy ? const _Spinner() : Text(context.l10n.continueLabel2),
      ),
    ]);
  }

  Widget _num(String n, String t) => Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: 22,
            height: 22,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: ThemeRoles.wellFill(context), shape: BoxShape.circle),
            child: Text(n, style: TextStyle(fontSize: AppText.small, fontWeight: FontWeight.w700, color: ThemeRoles.wellInk(context))),
          ),
          const SizedBox(width: 8),
          Expanded(child: Text(t)),
        ]),
      );
}
