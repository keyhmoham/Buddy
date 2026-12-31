import 'package:flutter/material.dart';

import 'browser_chrome_stub.dart' if (dart.library.js_interop) 'browser_chrome_web.dart' as browser;

/// Paints the browser's own bars (address bar, bottom gesture bar) in the colour of the page the person sees,
/// and again whenever the theme, the accent or light/dark changes. Does nothing outside a web build.
class BrowserChrome extends StatelessWidget {
  const BrowserChrome({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final color = Theme.of(context).scaffoldBackgroundColor;
    WidgetsBinding.instance.addPostFrameCallback((_) => browser.paint(color.toARGB32()));
    return child;
  }
}
