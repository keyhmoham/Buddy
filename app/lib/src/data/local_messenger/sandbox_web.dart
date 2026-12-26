import 'dart:js_interop';

import 'package:web/web.dart' as web;

import 'protocol.dart';

/// A hidden iframe with `sandbox="allow-scripts"` (no `allow-same-origin`): an opaque origin, so the plugin
/// cannot read the app's storage, cookies or DOM, and its page policy forbids every network call.
/// The only way out is `postMessage`.
bool get sandboxSupported => true;

class IframeSandbox implements Transport {
  IframeSandbox(String html) {
    final f = web.document.createElement('iframe') as web.HTMLIFrameElement;
    f.setAttribute('sandbox', 'allow-scripts');
    f.setAttribute('aria-hidden', 'true');
    f.tabIndex = -1;
    f.setAttribute('style', 'position:absolute;width:0;height:0;border:0;opacity:0;pointer-events:none');
    f.referrerPolicy = 'no-referrer';
    f.srcdoc = html.toJS;
    _frame = f;
    _handler = ((web.MessageEvent e) {
      if (e.source == _frame.contentWindow && e.data.isA<JSString>()) _listener?.call((e.data as JSString).toDart);
    }).toJS;
    web.window.addEventListener('message', _handler);
    web.document.body!.appendChild(f);
  }

  late final web.HTMLIFrameElement _frame;
  late final JSFunction _handler;
  void Function(String)? _listener;

  @override
  void post(String message) => _frame.contentWindow?.postMessage(message.toJS, '*'.toJS);

  @override
  void onMessage(void Function(String message) listener) => _listener = listener;

  @override
  void onDead(void Function() listener) {}

  @override
  void close() {
    _listener = null;
    web.window.removeEventListener('message', _handler);
    _frame.remove();
  }
}

Transport createSandbox(String html) => IframeSandbox(html);
