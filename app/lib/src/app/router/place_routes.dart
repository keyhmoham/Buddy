import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../domain/models/chat_summary.dart';
import '../../features/chats/presentation/chat_list_entries.dart';
import '../../features/chats/presentation/chat_places.dart';
import '../../features/explore/presentation/explore_search.dart';
import '../../features/settings/presentation/settings_entry.dart';
import '../../features/settings/presentation/settings_pane.dart';
import '../../features/workspace/presentation/workspace_entry.dart' as workspace;
import '../../shared/navigation/app_paths.dart';
import '../../shared/navigation/app_routes.dart';
import 'app_place.dart';
import 'messenger_pages.dart';
import 'not_found_page.dart';
import 'over_pages.dart';
import 'place_list.dart';
import 'place_page.dart';

/// The places of the app, each with the pages that open from its list. [over]
/// are the pages that open over any of them.
List<RouteBase> placeRoutes({required GoRouterPageBuilder home, required List<RouteBase> over}) => [
  GoRoute(path: AppPaths.home, pageBuilder: home, routes: over),
  // A tab of a list is the same page as the list, and stands before what is
  // opened from it.
  for (final path in [
    for (final tab in AppPlace.chatTabs) AppPaths.chatList(tab),
    '${AppPaths.chatList(ChatFilter.messengers.name)}/:network',
    for (final scope in ExploreScope.values)
      if (scope != ExploreScope.all) AppPaths.search(tab: scope.name),
  ])
    GoRoute(path: path, pageBuilder: placeHome),
  GoRoute(
    path: AppPaths.chats,
    pageBuilder: placeHome,
    routes: [
      _assistant(),
      for (final page in chatListPages()) page.route(appNavigatorKey),
      for (final path in const ['spaces/:space', 'spaces/:space/:room', 'spaces/:space/:room/:thread'])
        GoRoute(path: path, pageBuilder: _space),
      ..._chats(),
    ],
  ),
  GoRoute(
    path: AppPaths.explore,
    pageBuilder: placeHome,
    // A chat beside the results it was found in.
    routes: [_assistant('chats/'), ..._chats('chats/')],
  ),
  GoRoute(
    path: AppPaths.settings,
    pageBuilder: placeHome,
    routes: [
      GoRoute(
        path: ':pane',
        pageBuilder: (context, state) => _beside(state, 'settings', (beside) {
          final pane = SettingsPane.named(state.pathParameters['pane']!);
          return pane == null ? const NotFoundPage() : settingsPage(pane, beside: beside);
        }),
      ),
    ],
  ),
  GoRoute(path: '${AppSection.theme.path}/:id', pageBuilder: placeHome),
];

/// Every part of the app starts on the same page, so that a phone keeps its
/// tabs as they were left.
Page<void> placeHome(BuildContext context, GoRouterState state) => PlacePage(
  key: const ValueKey('home'),
  name: state.matchedLocation,
  child: PlaceHome(address: state.uri, known: state.extra),
);

/// A page opened from the list of its place. [key] says which one it is: two
/// addresses with the same are two parts of one page, which stays.
Page<void> _beside(GoRouterState state, String key, Widget Function(bool beside) child) => PlacePage(
  key: ValueKey(key),
  name: state.uri.path,
  child: Builder(builder: (context) => child(PlaceScope.isSplit(context))),
);

GoRoute _assistant([String before = '']) => GoRoute(
  path: '${before}assistant',
  pageBuilder: (context, state) {
    final draft = AssistantDraft.of(state.extra);
    if (PlaceLayout.of(context, AppSection.chats) == PlaceLayout.phone) {
      return SheetPage(
        key: const ValueKey('assistant sheet'),
        name: state.uri.path,
        child: Builder(
          builder: (context) => AssistantPlace(
            draft: draft,
            bottomInset: MediaQuery.viewPaddingOf(context).bottom,
            onBack: () => Navigator.of(context).maybePop(),
          ),
        ),
      );
    }
    return PlacePage(
      key: const ValueKey('assistant'),
      name: state.uri.path,
      child: Builder(
        builder: (context) => AssistantPlace(
          draft: draft,
          onBack: PlaceScope.isSplit(context) ? null : () => Navigator.of(context).maybePop(),
        ),
      ),
    );
  },
);

/// The chats of the person, in Chats or with [before] in front of them.
List<GoRoute> _chats([String before = '']) => [
  GoRoute(
    path: '$before:peer',
    pageBuilder: (context, state) {
      final peer = state.pathParameters['peer']!;
      return _beside(
        state,
        'chat $peer',
        (beside) => DirectChatPlace(peer: peer, known: _rowOf(state), beside: beside),
      );
    },
  ),
  GoRoute(
    path: '$before:network/:chat',
    pageBuilder: (context, state) {
      final id = state.pathParameters['chat']!;
      return _beside(
        state,
        'messenger $id',
        (beside) => MessengerChatPlace(id: id, known: _rowOf(state), beside: beside),
      );
    },
    routes: [
      if (before.isEmpty)
        for (final page in messengerChatPages()) page.route(appNavigatorKey),
    ],
  ),
];

ChatSummary? _rowOf(GoRouterState state) => switch (state.extra) {
  final ChatSummary row => row,
  _ => null,
};

/// A space, whose rooms and their threads are parts of its page.
Page<void> _space(BuildContext context, GoRouterState state) {
  final space = state.pathParameters['space']!;
  return PlacePage(
    key: ValueKey('space $space'),
    name: state.uri.path,
    child: Builder(
      builder: (context) {
        final layout = PlaceScope.of(context);
        return workspace.spacePage(
          spaceId: space,
          name: state.extra is String ? state.extra! as String : '',
          roomId: state.pathParameters['room'] ?? '',
          threadId: state.pathParameters['thread'] ?? '',
          onPlace: (room, thread, {required corrected}) {
            final to = AppPaths.space(space, room: room, thread: thread);
            corrected ? AppRoutes.current.correct(context, to) : AppRoutes.current.go(context, to);
          },
          onLeave: layout == PlaceLayout.split ? null : () => Navigator.of(context).maybePop(),
          desktopShell: layout != PlaceLayout.phone,
        );
      },
    ),
  );
}
