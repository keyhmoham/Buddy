import 'dart:js_interop';

import 'package:web/web.dart' as web;

const inBrowser = true;

void travel(int pages) => web.window.history.go(pages);

/// Flutter's engine wraps what the app keeps, to count its own entries.
Object? kept() => switch (web.window.history.state?.dartify()) {
  {'state': final Object? kept} => kept,
  _ => null,
};
