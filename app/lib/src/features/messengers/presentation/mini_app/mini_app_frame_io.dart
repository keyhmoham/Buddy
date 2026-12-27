import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_inappwebview/flutter_inappwebview.dart';

/// Whether a web view can run here (flutter_inappwebview has none on Linux).
bool get miniAppFrameSupported =>
    !kIsWeb &&
    const {
      TargetPlatform.android,
      TargetPlatform.iOS,
      TargetPlatform.macOS,
      TargetPlatform.windows,
    }.contains(defaultTargetPlatform);

/// Defined before the page's own scripts: `telegram-web-app.js` calls `TelegramWebviewProxy.postEvent`
/// when it is there, with the data already a JSON string.
const _proxy = '''
window.TelegramWebviewProxy = {
  postEvent: function (eventType, eventData) {
    window.flutter_inappwebview.callHandler('telegramEvent', eventType, eventData);
  }
};
''';

Widget miniAppFrame({
  Key? key,
  required String url,
  required void Function(String type, Object? data) onEvent,
  required void Function(void Function(String type, Object? data) send) onReady,
  required void Function({required bool loading, String? error}) onStatus,
  required Future<void> Function(Uri url) openExternal,
  required Color background,
}) => _MiniAppWebView(
  key: key,
  url: url,
  onEvent: onEvent,
  onReady: onReady,
  onStatus: onStatus,
  openExternal: openExternal,
  background: background,
);

class _MiniAppWebView extends StatefulWidget {
  const _MiniAppWebView({
    super.key,
    required this.url,
    required this.onEvent,
    required this.onReady,
    required this.onStatus,
    required this.openExternal,
    required this.background,
  });
  final String url;
  final void Function(String type, Object? data) onEvent;
  final void Function(void Function(String type, Object? data) send) onReady;
  final void Function({required bool loading, String? error}) onStatus;
  final Future<void> Function(Uri url) openExternal;
  final Color background;

  @override
  State<_MiniAppWebView> createState() => _MiniAppWebViewState();
}

class _MiniAppWebViewState extends State<_MiniAppWebView> {
  InAppWebViewController? _web;

  /// `Telegram.WebView.receiveEvent` is what the page's script listens on.
  void _send(String type, Object? data) {
    final js =
        'window.Telegram && Telegram.WebView && Telegram.WebView.receiveEvent(${jsonEncode(type)}, ${jsonEncode(data)});';
    unawaited(_web?.evaluateJavascript(source: js));
  }

  @override
  Widget build(BuildContext context) {
    return InAppWebView(
      gestureRecognizers: {const Factory<EagerGestureRecognizer>(EagerGestureRecognizer.new)},
      initialUrlRequest: URLRequest(url: WebUri(widget.url)),
      initialUserScripts: UnmodifiableListView([
        UserScript(source: _proxy, injectionTime: UserScriptInjectionTime.AT_DOCUMENT_START),
      ]),
      initialSettings: InAppWebViewSettings(
        javaScriptEnabled: true,
        domStorageEnabled: true,
        transparentBackground: false,
        mediaPlaybackRequiresUserGesture: false,
        allowsInlineMediaPlayback: true,
        supportMultipleWindows: true,
        javaScriptCanOpenWindowsAutomatically: false,
        useShouldOverrideUrlLoading: true,
        isInspectable: kDebugMode,
        algorithmicDarkeningAllowed: false,
        forceDark: ForceDark.OFF,
        // The page is the mini app, not a browser: no zoom, no text-size changes.
        supportZoom: false,
      ),
      onWebViewCreated: (c) {
        _web = c;
        c.addJavaScriptHandler(
          handlerName: 'telegramEvent',
          callback: (args) {
            if (args.isEmpty) return null;
            Object? data;
            if (args.length > 1) {
              final raw = args[1];
              if (raw is String && raw.isNotEmpty) {
                try {
                  data = jsonDecode(raw);
                } catch (_) {}
              } else {
                data = raw;
              }
            }
            widget.onEvent('${args[0]}', data);
            return null;
          },
        );
        widget.onReady(_send);
      },
      onLoadStart: (_, _) => widget.onStatus(loading: true),
      onLoadStop: (_, _) => widget.onStatus(loading: false),
      onReceivedError: (_, request, error) {
        if (request.isForMainFrame == false) return;
        widget.onStatus(loading: false, error: error.description);
      },
      onReceivedHttpError: (_, request, response) {
        if (request.isForMainFrame == false) return;
        widget.onStatus(loading: false, error: 'HTTP ${response.statusCode ?? ''}'.trim());
      },
      shouldOverrideUrlLoading: (_, action) async {
        final url = action.request.url;
        if (url == null) return NavigationActionPolicy.ALLOW;
        final web = url.scheme == 'http' || url.scheme == 'https';
        final telegram = web && (url.host == 't.me' || url.host == 'telegram.me');
        if (web && !telegram) return NavigationActionPolicy.ALLOW;
        if (url.scheme == 'about' || url.scheme == 'data' || url.scheme == 'blob') return NavigationActionPolicy.ALLOW;
        await widget.openExternal(Uri.parse(url.toString()));
        return NavigationActionPolicy.CANCEL;
      },
      onCreateWindow: (_, action) async {
        final url = action.request.url;
        if (url != null) await widget.openExternal(Uri.parse(url.toString()));
        return false;
      },
      onPermissionRequest: (_, request) async =>
          PermissionResponse(resources: request.resources, action: PermissionResponseAction.GRANT),
    );
  }
}

/// Telegram keeps each mini app's data apart; a shared web view does not, so what the page stored
/// (cookies, local storage, caches of its own site) is removed when it closes and no mini app can
/// read another's. A mini app starts clean each time: it signs in again with the data Telegram
/// signs, which is what its login is anyway. Best effort per platform: Android removes by origin,
/// iOS and macOS by site record, Windows has neither and keeps the data.
Future<void> forgetMiniAppData(Uri url) async {
  if (!miniAppFrameSupported || url.host.isEmpty) return;
  try {
    final web = WebUri(url.toString());
    final cookies = await CookieManager.instance().getCookies(url: web);
    for (final c in cookies) {
      await CookieManager.instance().deleteCookie(url: web, name: c.name, domain: c.domain, path: c.path ?? '/');
    }
  } catch (_) {}
  try {
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        await WebStorageManager.instance().deleteOrigin(origin: url.origin);
      case TargetPlatform.iOS || TargetPlatform.macOS:
        final types = {
          WebsiteDataType.WKWebsiteDataTypeLocalStorage,
          WebsiteDataType.WKWebsiteDataTypeSessionStorage,
          WebsiteDataType.WKWebsiteDataTypeIndexedDBDatabases,
          WebsiteDataType.WKWebsiteDataTypeDiskCache,
          WebsiteDataType.WKWebsiteDataTypeMemoryCache,
          WebsiteDataType.WKWebsiteDataTypeCookies,
        };
        final records = await WebStorageManager.instance().fetchDataRecords(dataTypes: types);
        final mine = [
          for (final r in records)
            if ((r.displayName ?? '').isNotEmpty &&
                (url.host == r.displayName || url.host.endsWith('.${r.displayName}')))
              r,
        ];
        if (mine.isNotEmpty) await WebStorageManager.instance().removeDataFor(dataTypes: types, dataRecords: mine);
      default:
        break;
    }
  } catch (_) {}
}
