import 'package:flutter/widgets.dart';

import 'account_profile.dart';
import 'bot_profile.dart';
import 'room_profile.dart';
import 'space_profile.dart';

/// The profile of what a list or a search calls [title].
///
/// [section] says what kind of thing it is, by the word its list has: Users,
/// Agents, Apps, Spaces or Rooms. With an [id] it is read directly, without
/// one it is looked for by its name, in the space [spaceId] first.
Widget entityProfile({required String section, String id = '', String title = '', String spaceId = ''}) =>
    switch (section) {
      'Users' => AccountProfilePage(accountId: id, handle: title),
      'Agents' || 'Apps' => BotProfilePage(isAgent: section == 'Agents', botId: id, name: title, spaceId: spaceId),
      'Spaces' => SpaceProfilePage(spaceId: id, name: title),
      'Rooms' => RoomProfilePage(roomId: id, name: title, spaceId: spaceId),
      _ => throw ArgumentError.value(section, 'section'),
    };
