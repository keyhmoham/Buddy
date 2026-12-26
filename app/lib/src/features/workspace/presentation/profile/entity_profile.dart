import 'package:flutter/widgets.dart';

import '../../../../shared/app_dependencies.dart';
import '../../../../shared/profile/profile_page.dart';
import 'account_profile.dart';
import 'bot_profile.dart';
import 'room_profile.dart';
import 'space_profile.dart';

/// Opens the profile of the account [accountId] (known as [handle]).
Future<void> showAccountProfile(
  BuildContext context,
  AppDependencies dependencies, {
  required String accountId,
  String handle = '',
}) => openEntityProfile(
  context,
  dependencies,
  section: 'Users',
  title: handle,
  id: accountId,
);

/// Opens the profile of what a list or a search calls [title].
///
/// [section] says what kind of thing it is, by the word its list has: Users,
/// Agents, Apps, Spaces (or Workspaces) or Rooms. It is never shown, so it is
/// not translated. With an [id] it is read directly, without one it is looked
/// for by its name, in the space [spaceId] first.
Future<void> openEntityProfile(
  BuildContext context,
  AppDependencies? dependencies, {
  required String section,
  required String title,
  String id = '',
  String spaceId = '',
}) async {
  if (dependencies == null) return;
  final Widget page = switch (section) {
    'Users' => AccountProfilePage(
      dependencies: dependencies,
      accountId: id,
      handle: title,
    ),
    'Agents' || 'Apps' => BotProfilePage(
      dependencies: dependencies,
      isAgent: section == 'Agents',
      botId: id,
      name: title,
      spaceId: spaceId,
    ),
    'Spaces' || 'Workspaces' => SpaceProfilePage(
      dependencies: dependencies,
      spaceId: id,
      name: title,
    ),
    'Rooms' => RoomProfilePage(
      dependencies: dependencies,
      roomId: id,
      name: title,
      spaceId: spaceId,
    ),
    _ => throw ArgumentError.value(section, 'section'),
  };
  await openProfile<void>(context, (_) => page);
}
