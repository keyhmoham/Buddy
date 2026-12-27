import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

import 'protocol.dart';

/// Whether a plugin sandbox can run here: a headless web view exists on Android, iOS, macOS and Windows.
bool get sandboxSupported => const {
  TargetPlatform.android,
  TargetPlatform.iOS,
  TargetPlatform.macOS,
  TargetPlatform.windows,
}.contains(defaultTargetPlatform);

// The runtime posts to `window.ReactNativeWebView` when it finds one (it is the Expo client's runtime, reused as it is).
const _bridge =
    'window.ReactNativeWebView={postMessage:function(s){window.flutter_inappwebview.callHandler("lm",s);}};';

/// One plugin in a headless web view: incognito, no file access, navigation blocked, messages are strings only.
///
/// NOT TESTED on a device. Unverified: that the document-start script is exempt from the page's CSP on
/// every platform (it is injected by the web view, not by the page), and the memory and start-up cost of
/// a 26 MB WASM module in a headless web view on a low-end phone.
class HeadlessSandbox implements Transport {
  HeadlessSandbox(String html) {
    _web = HeadlessInAppWebView(
      initialData: InAppWebViewInitialData(
        data: html,
        baseUrl: WebUri('about:blank'),
        historyUrl: WebUri('about:blank'),
      ),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: false,
        cacheEnabled: false,
        incognito: true,
        allowFileAccess: false,
        allowContentAccess: false,
        thirdPartyCookiesEnabled: false,
        supportMultipleWindows: false,
        javaScriptCanOpenWindowsAutomatically: false,
        mixedContentMode: MixedContentMode.MIXED_CONTENT_NEVER_ALLOW,
        allowsLinkPreview: false,
      ),
      initialUserScripts: UnmodifiableListView([
        UserScript(source: _bridge, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
      ]),
      onWebViewCreated: (c) {
        _c = c;
        c.addJavaScriptHandler(
          handlerName: 'lm',
          callback: (args) {
            if (args.isNotEmpty && args.first is String) _listener?.call(args.first as String);
            return null;
          },
        );
        for (final m in _queue) {
          _deliver(m);
        }
        _queue.clear();
      },
      shouldOverrideUrlLoading: (c, a) async => NavigationActionPolicy.CANCEL,
      onRenderProcessGone: (c, d) => _dead?.call(),
      onWebContentProcessDidTerminate: (c) => _dead?.call(),
    );
    unawaited(_web.run());
  }

  late final HeadlessInAppWebView _web;
  InAppWebViewController? _c;
  final _queue = <String>[];
  void Function(String)? _listener;
  void Function()? _dead;

  void _deliver(String m) {
    // The message is a JSON string literal, so it cannot run as code.
    unawaited(_c?.evaluateJavascript(source: 'window.__decillionReceive(${jsonEncode(m)});true;'));
  }

  @override
  void post(String message) {
    if (_c == null) {
      _queue.add(message);
    } else {
      _deliver(message);
    }
  }

  @override
  void onMessage(void Function(String message) listener) => _listener = listener;

  @override
  void onDead(void Function() listener) => _dead = listener;

  @override
  void close() {
    _listener = null;
    _dead = null;
    unawaited(_web.dispose());
  }
}

Transport createSandbox(String html) => HeadlessSandbox(html);
