import 'dart:async';
import 'dart:collection';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import 'embedded_login.dart';

/// Whether a web view can run here (flutter_inappwebview has none on Linux).
bool get embeddedLoginSupported => const {
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
}.contains(defaultTargetPlatform);

const _pollEvery = Duration(milliseconds: 1500);

/// Signing in to a network inside the app: the network's own page in a web view. When the person
/// is signed in (the cookies the bridge asked for exist, the script it sent has answered, the page
/// is the one it named) the values go to [onResult] keyed by the bridge's field ids. The person
/// types their password into the network's page; this app never sees it.
///
/// NOT TESTED on a device or a real account. Cookies come from the platform's own store
/// (`CookieManager`), which on iOS (WKHTTPCookieStore) and Android (`CookieManager`) includes
/// HttpOnly cookies; that is the reason to expect this to work where the Expo client's web view
/// could not. Whether each network's sign-in page accepts an embedded web view is not known.
class EmbeddedLoginView extends StatefulWidget {
  const EmbeddedLoginView({
    super.key,
    this.height = 480,
    required this.plan,
    required this.networkName,
    required this.onResult,
    required this.onCancel,
    required this.onPaste,
  });
  final double height;
  final EmbedPlan plan;
  final String networkName;
  final void Function(Map<String, String> values) onResult;
  final VoidCallback onCancel;
  final VoidCallback onPaste;

  @override
  State<EmbeddedLoginView> createState() => _EmbeddedLoginViewState();
}

class _EmbeddedLoginViewState extends State<EmbeddedLoginView> {
  final _nonce = List.generate(4, (_) => Random.secure().nextInt(1 << 32).toRadixString(36)).join();
  InAppWebViewController? _web;
  Timer? _poll;
  String _url = '';
  final Map<String, dynamic> _extracted = {};
  final Map<String, String> _headers = {};
  bool _ready = false;
  bool _sent = false;
  String? _note;

  EmbedPlan get _plan => widget.plan;

  @override
  void initState() {
    super.initState();
    _url = _plan.url;
    unawaited(_prepare());
  }

  @override
  void dispose() {
    _poll?.cancel();
    if (!_sent) unawaited(_wipe());
    super.dispose();
  }

  /// Forget every cookie the web view holds: the sign-in must start from nothing (not as whoever
  /// was signed in before) and leave nothing behind.
  Future<void> _wipe() async {
    try {
      await CookieManager.instance().deleteAllCookies();
    } catch (_) {}
  }

  Future<void> _prepare() async {
    await _wipe();
    for (final c in _plan.initialCookies) {
      final host = c.domain.replaceFirst(RegExp(r'^\.'), '');
      try {
        await CookieManager.instance().setCookie(
          url: WebUri('https://$host/'),
          name: c.name,
          value: c.value,
          domain: c.domain,
          path: c.path,
          isSecure: c.secure,
          isHttpOnly: c.httpOnly,
        );
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() => _ready = true);
    _poll = Timer.periodic(_pollEvery, (_) => unawaited(_check(false)));
  }

  Future<List<JarCookie>> _readJar(List<String> urls) async {
    final out = <JarCookie>[];
    for (final u in urls) {
      try {
        final got = await CookieManager.instance().getCookies(url: WebUri(u));
        for (final c in got) {
          out.add(JarCookie(c.name, '${c.value}', c.domain ?? ''));
        }
      } catch (_) {
        // An address the store has nothing for.
      }
    }
    return out;
  }

  Future<void> _check(bool force) async {
    if (_sent || !_ready) return;
    final jar = await _readJar([..._plan.cookieUrls, _url]);
    final r = finished(_plan, url: _url, jar: jar, extracted: _extracted, headers: _headers, force: force);
    if (_sent || !mounted) return;
    if (r.done) {
      _sent = true;
      _poll?.cancel();
      await _wipe();
      widget.onResult(r.values);
    } else if (force) {
      setState(
        () => _note = r.missing.isEmpty
            ? appL10n.finishSigningInThenTryAgain
            : appL10n.notFoundYetFinish(r.missing.join(', ')),
      );
    }
  }

  void _inject() {
    if (_plan.extractJs.isNotEmpty && allowedUrl(_url, _plan)) {
      unawaited(_web?.evaluateJavascript(source: extractScript(_plan.extractJs, _nonce)));
    }
  }

  void _onPage(List<dynamic> args) {
    if (args.isEmpty || args.first is! String) return;
    final m = readMessage(args.first as String, _nonce);
    if (m is ExtractMessage) {
      _extracted.addAll(m.value);
      unawaited(_check(false));
    } else if (m is HeadersMessage) {
      _headers.addAll(m.value);
      unawaited(_check(false));
    }
    // An error is the script not working on this page (it is sent again on the next one).
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final hook = headerHook(_plan.headers, _nonce);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                context.l10n.signInTo(widget.networkName),
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            TextButton(onPressed: widget.onCancel, child: Text(context.l10n.cancel)),
          ],
        ),
        Text(
          context.l10n.signInOnItsOwnPage(widget.networkName, Brand.shown),
          style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
        ),
        if (_plan.hint.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 6)),
            child: Text(
              _plan.hint,
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
            ),
          ),
        SizedBox(height: context.space(8)),
        SizedBox(
          height: widget.height,
          child: _ready
              ? InAppWebView(
                  key: const ValueKey('login-webview'),
                  initialUrlRequest: URLRequest(url: WebUri(_plan.url)),
                  initialSettings: InAppWebViewSettings(
                    userAgent: _plan.userAgent.isEmpty ? null : _plan.userAgent,
                    javaScriptEnabled: true,
                    domStorageEnabled: true,
                    thirdPartyCookiesEnabled: true,
                    supportMultipleWindows: false,
                    javaScriptCanOpenWindowsAutomatically: false,
                  ),
                  initialUserScripts: UnmodifiableListView<UserScript>([
                    if (hook != null)
                      UserScript(
                        source: hook,
                        injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START,
                        forMainFrameOnly: false,
                      ),
                  ]),
                  onWebViewCreated: (c) {
                    _web = c;
                    c.addJavaScriptHandler(
                      handlerName: 'decillionLogin',
                      callback: (args) {
                        _onPage(args);
                        return null;
                      },
                    );
                  },
                  shouldOverrideUrlLoading: (c, action) async {
                    final u = action.request.url?.toString() ?? '';
                    // A frame inside the page (the CAPTCHA's) is the network's business; the page itself stays on the network's own domains.
                    if (action.isForMainFrame == false || allowedUrl(u, _plan)) return NavigationActionPolicy.ALLOW;
                    if (mounted) setState(() => _note = appL10n.pageOutsideThisSignIn);
                    return NavigationActionPolicy.CANCEL;
                  },
                  onUpdateVisitedHistory: (c, url, _) {
                    if (url != null) _url = url.toString();
                  },
                  onLoadStop: (c, url) {
                    if (url != null) _url = url.toString();
                    _inject();
                    unawaited(_check(false));
                  },
                )
              : const Center(child: CircularProgressIndicator()),
        ),
        if (_note != null)
          Padding(
            padding: context.insets(const EdgeInsets.only(top: 8)),
            child: Text(
              _note!,
              style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
            ),
          ),
        SizedBox(height: context.space(8)),
        Wrap(
          spacing: context.space(8),
          runSpacing: context.space(8),
          children: [
            FilledButton(
              key: const ValueKey('login-force'),
              onPressed: () => unawaited(_check(true)),
              child: Text(context.l10n.imSignedIn),
            ),
            TextButton(
              key: const ValueKey('login-paste-instead'),
              onPressed: widget.onPaste,
              child: Text(context.l10n.pasteInstead),
            ),
          ],
        ),
      ],
    );
  }
}
