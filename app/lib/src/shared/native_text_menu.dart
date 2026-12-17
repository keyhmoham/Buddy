import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Lets the browser's own menu open over a focused text field on the web.
///
/// The app draws its own menus, so the browser's right-click menu is off. But
/// Flutter's replacement text menu only lists Paste when the page may read
/// the clipboard, and that fails on plain http, in Firefox and Safari, and
/// when permission is refused. An empty field then has no menu items at all,
/// so nothing opens. A focused field is backed by a real browser input, and
/// the browser's menu for it always offers Cut, Copy and Paste.
///
/// [apply] is called with true while a text field has focus, and false
/// otherwise. It defaults to switching [BrowserContextMenu].
void installNativeTextMenu({
  FocusManager? focusManager,
  void Function(bool allow)? apply,
}) {
  final manager = focusManager ?? FocusManager.instance;
  final set = apply ?? _setBrowserMenu;
  bool? last;
  manager.addListener(() {
    final allow = _inTextField(manager.primaryFocus);
    if (allow == last) return;
    last = allow;
    set(allow);
  });
}

bool _inTextField(FocusNode? node) {
  final context = node?.context;
  if (context == null) return false;
  if (context.widget is EditableText) return true;
  return context.findAncestorWidgetOfExactType<EditableText>() != null;
}

void _setBrowserMenu(bool allow) {
  if (!kIsWeb) return;
  if (allow) {
    BrowserContextMenu.enableContextMenu();
  } else {
    BrowserContextMenu.disableContextMenu();
  }
}
