import 'dart:convert';
import 'dart:js_interop';
import 'dart:js_interop_unsafe';

import 'package:flutter/material.dart';

bool get miniAppFrameSupported => true;

@JS('window')
external JSObject get _window;

Widget miniAppFrame({
  Key? key,
  required String url,
  required void Function(String type, Object? data) onEvent,
  required void Function(void Function(String type, Object? data) send) onReady,
  required void Function({required bool loading, String? error}) onStatus,
  required Future<void> Function(Uri url) openExternal,
  required Color background,
}) => _MiniAppIframe(key: key, url: url, onEvent: onEvent, onReady: onReady, onStatus: onStatus);

class _MiniAppIframe extends StatefulWidget {
  const _MiniAppIframe({
    super.key,
    required this.url,
    required this.onEvent,
    required this.onReady,
    required this.onStatus,
  });
  final String url;
  final void Function(String type, Object? data) onEvent;
  final void Function(void Function(String type, Object? data) send) onReady;
  final void Function({required bool loading, String? error}) onStatus;

  @override
  State<_MiniAppIframe> createState() => _MiniAppIframeState();
}

class _MiniAppIframeState extends State<_MiniAppIframe> {
  JSObject? _iframe;
  JSFunction? _listener;

  @override
  void dispose() {
    final l = _listener;
    if (l != null) _window.callMethod<JSAny?>('removeEventListener'.toJS, 'message'.toJS, l);
    super.dispose();
  }

  void _created(Object element) {
    final iframe = element as JSObject;
    _iframe = iframe;
    // The page keeps its own origin (it is a real site with its own storage and login) but cannot
    // navigate the app away; Telegram Web frames mini apps the same way.
    iframe.callMethod<JSAny?>(
      'setAttribute'.toJS,
      'sandbox'.toJS,
      'allow-scripts allow-same-origin allow-forms allow-popups allow-popups-to-escape-sandbox allow-modals allow-downloads'
          .toJS,
    );
    iframe.callMethod<JSAny?>(
      'setAttribute'.toJS,
      'allow'.toJS,
      'camera; microphone; geolocation; clipboard-write; clipboard-read; fullscreen; autoplay; payment'.toJS,
    );
    final style = iframe.getProperty<JSObject>('style'.toJS);
    style
      ..setProperty('width'.toJS, '100%'.toJS)
      ..setProperty('height'.toJS, '100%'.toJS)
      ..setProperty('border'.toJS, 'none'.toJS)
      ..setProperty('display'.toJS, 'block'.toJS);
    final listener = ((JSObject event) {
      final source = event.getProperty<JSAny?>('source'.toJS);
      final own = _iframe?.getProperty<JSAny?>('contentWindow'.toJS);
      if (own == null || source == null || !source.strictEquals(own).toDart) return;
      final raw = event.getProperty<JSAny?>('data'.toJS).dartify();
      if (raw is! String) return;
      try {
        final m = jsonDecode(raw);
        if (m is Map && m['eventType'] is String) widget.onEvent(m['eventType'] as String, m['eventData']);
      } catch (_) {}
    }).toJS;
    _listener = listener;
    _window.callMethod<JSAny?>('addEventListener'.toJS, 'message'.toJS, listener);
    iframe.setProperty('onload'.toJS, ((JSAny? _) => widget.onStatus(loading: false)).toJS);
    widget.onStatus(loading: true);
    iframe.setProperty('src'.toJS, widget.url.toJS);
    widget.onReady((type, data) {
      final target = _iframe?.getProperty<JSObject?>('contentWindow'.toJS);
      target?.callMethod<JSAny?>('postMessage'.toJS, jsonEncode({'eventType': type, 'eventData': data}).toJS, '*'.toJS);
    });
  }

  @override
  Widget build(BuildContext context) => HtmlElementView.fromTagName(tagName: 'iframe', onElementCreated: _created);
}

/// A page in a frame keeps its own site's storage in the browser; nothing here can or should clear it.
Future<void> forgetMiniAppData(Uri url) async {}
