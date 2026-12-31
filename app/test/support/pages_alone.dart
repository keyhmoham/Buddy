import 'dart:async';

import 'package:flutter/material.dart';
import 'package:tooti/src/app/router/app_navigation.dart';
import 'package:tooti/src/app/router/over_page.dart';
import 'package:tooti/src/app/router/over_pages.dart';
import 'package:tooti/src/core/l10n/l10n.dart';
import 'package:tooti/src/design/layout/breakpoints.dart';
import 'package:tooti/src/design/widgets/app_form.dart';
import 'package:tooti/src/design/widgets/app_sheet.dart';
import 'package:tooti/src/design/widgets/docked_panel.dart';
import 'package:tooti/src/design/widgets/panel_page.dart';
import 'package:tooti/src/domain/models/chat_summary.dart';
import 'package:tooti/src/features/chats/presentation/chat_places.dart';
import 'package:tooti/src/features/settings/presentation/settings_entry.dart';
import 'package:tooti/src/features/settings/presentation/settings_pane.dart';
import 'package:tooti/src/features/workspace/presentation/workspace_entry.dart';
import 'package:tooti/src/shared/navigation/app_paths.dart';

import 'address_match.dart';

/// Opens pages in a test that shows one page without the app around it: there
/// is no router then, and what the page opens goes on its own navigator, as
/// the panel or the page it is in the app.
class PagesAlone extends AppNavigation {
  const PagesAlone();

  @override
  Future<Object?> open(BuildContext context, String path, {Object? known}) async {
    if (AppNavigation.routerOf(context) != null) return super.open(context, path, known: known);
    final uri = Uri.parse(path);
    if (_place(uri, known) case final place?) return _push(context, place);
    for (final (path, over) in everyOverPage()) {
      final names = matchAddress(path, uri.pathSegments);
      if (names == null) continue;
      final page = over.child(path: names, query: uri.queryParameters, known: known);
      if (over.shape == OverShape.form) return showAppForm<Object>(context, page);
      if (over.shape != OverShape.panel) return _push(context, page);
      if (MediaQuery.sizeOf(context).width >= Breakpoints.expanded) {
        return showDockedPanel<Object>(context: context, builder: (_) => page, width: over.width, edge: over.edge);
      }
      return over.narrow == NarrowPanel.page
          ? _push(context, page)
          : showAppSheet<Object>(context, page, heightFactor: .94);
    }
    throw ArgumentError.value(path, 'path', 'is no page of the app');
  }

  @override
  void go(BuildContext context, String path, {Object? known}) {
    if (AppNavigation.routerOf(context) != null) return super.go(context, path, known: known);
    // The list of chats is what stands under everything here.
    if (path == AppPaths.chats) return Navigator.of(context, rootNavigator: true).popUntil((page) => page.isFirst);
    final settings = context.findAncestorStateOfType<_SettingsAloneState>();
    final pane = _paneAt(Uri.parse(path));
    if (settings != null && pane != null && settings._wide) return settings._show(pane);
    unawaited(open(context, path, known: known));
  }

  @override
  void move(BuildContext context, String path, {Object? known}) {
    // Without an address there is nothing to change: the page has turned.
    if (AppNavigation.routerOf(context) != null) super.move(context, path, known: known);
  }

  @override
  void openChat(BuildContext context, ChatSummary chat) {
    if (AppNavigation.routerOf(context) != null) return super.openChat(context, chat);
    unawaited(
      _push(
        context,
        chat.isBridged
            ? MessengerChatPlace(id: chat.roomId, known: chat)
            : DirectChatPlace(peer: chat.peer?.id ?? '', known: chat),
      ),
    );
  }

  static Widget? _place(Uri uri, Object? known) => switch (uri.pathSegments) {
    ['settings', _] => settingsPage(_paneAt(uri)!),
    ['chats', 'spaces', final space] => spacePage(spaceId: space, name: known is String ? known : ''),
    ['chats', 'spaces', final space, final room] => spacePage(spaceId: space, roomId: room),
    ['chats', 'spaces', final space, final room, final thread] => spacePage(
      spaceId: space,
      roomId: room,
      threadId: thread,
    ),
    _ => null,
  };

  static SettingsPane? _paneAt(Uri uri) => switch (uri.pathSegments) {
    ['settings', final name] => SettingsPane.named(name),
    _ => null,
  };

  static Future<Object?> _push(BuildContext context, Widget page) =>
      Navigator.of(context, rootNavigator: true).push<Object>(MaterialPageRoute(builder: (_) => page));
}

/// The settings without the app around them: the list, and on a wide window
/// the chosen page beside it.
class SettingsAlone extends StatefulWidget {
  const SettingsAlone({super.key});

  @override
  State<SettingsAlone> createState() => _SettingsAloneState();
}

class _SettingsAloneState extends State<SettingsAlone> {
  SettingsPane _pane = SettingsPane.first;

  bool get _wide => AppWindowClass.of(context).hasSupportingPane;

  void _show(SettingsPane pane) => setState(() => _pane = pane);

  @override
  Widget build(BuildContext context) => Scaffold(
    body: _wide
        ? Row(
            children: [
              SizedBox(
                width: 360,
                child: YouPage(selected: _pane, top: Text(context.l10n.settings)),
              ),
              Expanded(child: settingsPage(_pane, beside: true)),
            ],
          )
        : YouPage(top: Text(context.l10n.settings)),
  );
}
