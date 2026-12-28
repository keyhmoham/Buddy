import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_login.dart';
import 'login/embedded_login.dart';
import 'login/embedded_login_view.dart';
import 'login/login_tutorials.dart';
import 'login/phone_countries.dart';
import 'login/phone_field.dart';
import 'login/remote_window.dart';
import 'login_flow_parts.dart';
import 'platform_traits.dart';

/// Connects an account of [platform]: the gateway hands over the bridge's own
/// login, one step at a time, and this draws each step. It never knows what a
/// network's login is like; it knows the few kinds of step there are (a form,
/// something to scan and wait on, a web page, done). Returns true once an
/// account was connected.
Future<bool> showLoginFlow(
  BuildContext context,
  MessengerApi api,
  MessengerPlatform platform, {
  LoginSignIn signIn = LoginSignIn.auto,
  bool local = false,
}) async {
  final done = await showAppForm<bool>(
    context,
    LoginFlowSheet(api: api, platform: platform, signIn: signIn, local: local),
  );
  return done ?? false;
}

/// How a step that wants a web sign-in is done: on the network's own page (a web view, or the
/// node's browser where the app cannot read cookies), or only by pasting.
enum LoginSignIn { auto, pasteOnly }

class LoginFlowSheet extends StatefulWidget {
  const LoginFlowSheet({
    super.key,
    required this.api,
    required this.platform,
    this.signIn = LoginSignIn.auto,
    this.local = false,
  });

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
        // The login goes on: the person corrects what they gave and sends it again.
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
        e.key: ?_valueOf(e.key, e.value.text),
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
            padding: context.insets(EdgeInsets.fromLTRB(24, compact ? 4 : 24, 24, 24)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    PlatformBadge(platform: widget.platform.id, size: 48),
                    SizedBox(width: context.space(14)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          EyebrowLabel(context.l10n.connect),
                          Text(
                            widget.platform.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.text.title,
                              height: 1.15,
                              letterSpacing: -.4,
                              fontWeight: context.weight(700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(tooltip: context.l10n.cancel, onPressed: _cancel, icon: const Icon(AppIcons.close)),
                  ],
                ),
                if (lead.isNotEmpty && _error == null && step?.type != 'cookies') ...[
                  SizedBox(height: context.space(12)),
                  Text(
                    lead,
                    style: TextStyle(fontSize: context.text.body, height: 1.4, color: scheme.onSurfaceVariant),
                  ),
                ],
                SizedBox(height: context.space(20)),
                if (_error != null) _errorCard(context),
                if (_step == null && _error == null && widget.platform.flows.length > 1) _flowPicker(context),
                if (_step == null && _busy)
                  Padding(
                    padding: context.insets(const EdgeInsets.all(24)),
                    child: const Center(child: CircularProgressIndicator()),
                  ),
                if (_step != null) ...[
                  // The paste screen of a cookies step has its own, longer guide (`CookiePaste`).
                  if (!(_step!.type == 'cookies' && (_pasteInstead || widget.signIn == LoginSignIn.pasteOnly)))
                    if (tutorialFor(widget.platform.id, widget.platform.name, _step!.stepId, _step!.type) case final t?)
                      Padding(
                        padding: context.insets(const EdgeInsets.only(bottom: 16)),
                        child: TutorialCard(
                          key: ValueKey('tutorial-${_step!.stepId}'),
                          tutorial: t,
                          open: _step!.type != 'cookies',
                        ),
                      ),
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
    if (id.contains('token') || id.contains('app') || id.contains('bot') || id.contains('api')) {
      return AppIcons.keyRound;
    }
    if (id.contains('email')) return AppIcons.at;
    return AppIcons.globe;
  }

  Widget _flowPicker(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      AppFieldLabel(context.l10n.howDoYouWantToConnect),
      QuietList(
        children: [
          for (final f in widget.platform.flows)
            QuietTile(
              key: ValueKey('flow-${f.id}'),
              icon: _flowIcon(f),
              label: f.name.isEmpty ? f.id : f.name,
              subtitle: f.description.isEmpty ? null : f.description,
              onTap: _busy ? null : () => _start(f),
            ),
        ],
      ),
    ],
  );

  Widget _errorCard(BuildContext context) {
    final e = _error!;
    final danger = AppColors.dangerOf(context);
    final scheme = Theme.of(context).colorScheme;
    return Padding(
      padding: context.insets(const EdgeInsets.only(bottom: 16)),
      child: SoftCard(
        accent: danger,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(AppIcons.circleAlert, color: danger, size: context.iconSize(20)),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: Text(
                    e.message,
                    style: TextStyle(fontSize: context.text.body, height: 1.35, fontWeight: context.weight(600)),
                  ),
                ),
              ],
            ),
            if (e.source == 'bridge' && e.code.isNotEmpty)
              Padding(
                padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 30, top: 4)),
                child: Text(
                  e.code,
                  style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
                ),
              ),
            SizedBox(height: context.space(12)),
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
          ],
        ),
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
              child: TextButton(
                key: const ValueKey('login-use-page'),
                onPressed: () => setState(() => _pasteInstead = false),
                child: Text(context.l10n.signInOnThePageInstead),
              ),
            ),
          if (step.link case final url?)
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 18)),
              child: OutlinedButton.icon(
                key: const ValueKey('login-open-link'),
                onPressed: () => openOutside(context, url),
                icon: const Icon(AppIcons.externalLink),
                label: Text(context.l10n.openPage),
              ),
            ),
          Form(
            key: _form,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                for (final f in step.fields)
                  Padding(padding: context.insets(const EdgeInsets.only(bottom: 18)), child: _field(f)),
              ],
            ),
          ),
          if (_inputProblem case final problem?)
            Padding(
              padding: context.insets(const EdgeInsets.only(bottom: 12)),
              child: Text(problem, style: text.bodyMedium?.copyWith(color: AppColors.dangerOf(context))),
            ),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              onPressed: _busy ? null : _submitForm,
              child: _busy ? const Spinner() : Text(context.l10n.continueLabel2),
            ),
          ),
        ];
      case 'display_and_wait':
        final d = step.display;
        return [
          if (d != null && d.kind == 'qr')
            Center(
              child: DecoratedBox(
                decoration: ShapeDecoration(color: Colors.white, shape: context.style.shape(AppShape.innerOf(context))),
                child: Padding(
                  padding: context.insets(const EdgeInsets.all(6)),
                  child: QrView(data: d.data),
                ),
              ),
            ),
          if (d != null && d.kind == 'emoji')
            SoftCard(
              child: Center(child: Text(d.data, style: const TextStyle(fontSize: 56))),
            ),
          if (d != null && d.kind == 'code')
            SoftCard(
              child: Row(
                children: [
                  Expanded(
                    child: SelectableText(
                      d.data,
                      textAlign: TextAlign.center,
                      style: text.headlineMedium?.copyWith(
                        fontFamily: 'monospace',
                        letterSpacing: 4,
                        fontWeight: context.weight(700),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: context.l10n.copyTheCode,
                    onPressed: () async {
                      await Clipboard.setData(ClipboardData(text: d.data));
                      if (context.mounted) context.showMessage(context.l10n.codeCopied);
                    },
                    icon: const Icon(AppIcons.copy),
                  ),
                ],
              ),
            ),
          SizedBox(height: context.space(20)),
          const Center(child: Waiting()),
        ];
      case 'complete':
        return [
          Center(
            child: Padding(
              padding: context.insets(const EdgeInsets.all(16)),
              child: Icon(AppIcons.circleCheck, size: context.iconSize(48), color: AppColors.successOf(context)),
            ),
          ),
        ];
      case 'cookies':
        final plan = _pasteInstead || widget.signIn == LoginSignIn.pasteOnly
            ? const Embeddable.no('chosen')
            : embedPlan(step.cookies);
        if (plan.ok) return [_signInOnPage(step, plan.plan!, 'cookies')];
        return [
          CookiesStep(
            key: ValueKey('cookies-${step.stepId}'),
            platformName: widget.platform.name,
            cookies: step.cookies,
            problem: _inputProblem,
            busy: _busy,
            onSubmit: (pasted) =>
                _run(() => widget.api.loginStep(step.processId, step.stepId, 'cookies', const {}, paste: pasted)),
          ),
        ];
      default:
        return [Unsupported(context.l10n.thisKindOfSignInStep(step.type))];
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
        onResult: (values) => _run(
          () => type == 'cookies'
              ? widget.api.loginStep(step.processId, step.stepId, 'cookies', const {}, paste: jsonEncode(values))
              : widget.api.loginStep(step.processId, step.stepId, 'user_input', values),
        ),
        onCancel: _cancel,
        onPaste: onPaste,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (plan.hint.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Text(plan.hint, style: TextStyle(fontSize: context.text.small)),
          ),
        RemoteWindow(
          key: ValueKey('remote-${step.stepId}'),
          networkName: name,
          open: (w, h) => widget.api.browserStart(step.processId, width: w, height: h),
          onDone: (session) =>
              _run(() => widget.api.loginStep(step.processId, step.stepId, type, const {}, browser: session.session)),
          onCancel: _cancel,
          onPaste: onPaste,
        ),
      ],
    );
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
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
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
        ],
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
      ],
    );
  }
}
