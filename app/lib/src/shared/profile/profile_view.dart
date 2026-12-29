import 'package:flutter/widgets.dart';

/// The places a profile is made of, in the order every profile has them. A
/// profile fills the ones its network or its kind has something for; the
/// others are not on the page.
enum ProfilePlace {
  /// A few numbers side by side.
  facts,

  /// What they tell in pictures for a day, and what they kept of it.
  stories,

  /// Pictures, files and links they share with the reader.
  media,

  /// What is known about them.
  about,

  /// The rooms of a space.
  rooms,

  /// Who is in it.
  members,

  /// What they wrote.
  posts,

  /// How it runs, what it uses, what it costs.
  details,

  /// What the network does not tell.
  note,

  /// The way out of it.
  leave,
}

/// One part of a profile, in its [place].
class ProfileModule {
  const ProfileModule(this.place, this.child);
  final ProfilePlace place;
  final Widget child;
}

/// A long list at the end of a profile, drawn as it is scrolled to: what a person of a network posted.
class ProfileFeed {
  const ProfileFeed({required this.sliver, this.above, this.below, this.onNearEnd});

  /// Over the list: the tabs of its kinds.
  final Widget? above;
  final Widget sliver;

  /// Under it: that more is on its way, or why there is nothing.
  final Widget? below;

  /// Asks for the next page.
  final VoidCallback? onNearEnd;
}

/// Something to do on a profile: a tile under the name, or a line of its menu.
class ProfileCommand {
  const ProfileCommand({
    required this.id,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
  });

  /// Its key on the page.
  final String id;
  final IconData icon;
  final String label;

  /// Null while it cannot be done. The context is the button's own.
  final void Function(BuildContext context)? onTap;
  final bool danger;
}

/// Everything a profile page draws, the same for a person, an agent, a group,
/// a channel, a space or a room of any network.
class ProfileView {
  const ProfileView({
    required this.avatar,
    required this.name,
    this.banner,
    this.nameKey = const ValueKey('profile-name'),
    this.status = '',
    this.online = false,
    this.verified = false,
    this.bot = false,
    this.warning = '',
    this.actions = const [],
    this.menu = const [],
    this.modules = const [],
    this.feed,
  });

  /// The wide picture some have over everything.
  final Widget? banner;

  /// The picture, `profileAvatarSize` wide.
  final Widget avatar;
  final String name;
  final Key nameKey;

  /// Who or where they are, in one line.
  final String status;

  /// Someone is here now: [status] takes the accent.
  final bool online;
  final bool verified;
  final bool bot;

  /// The network calls the account a scam.
  final String warning;

  /// The most important first: [tiles] of them stand under the name.
  final List<ProfileCommand> actions;
  final List<ProfileCommand> menu;
  final List<ProfileModule> modules;
  final ProfileFeed? feed;

  /// How many actions stand side by side; the rest lead the menu.
  static const tiles = 4;

  Iterable<ProfileCommand> get shownActions => actions.take(tiles);
  List<ProfileCommand> get shownMenu => [...actions.skip(tiles), ...menu];

  /// The modules in the order of their places, whatever order they came in.
  List<Widget> get shownModules => [
    for (final place in ProfilePlace.values)
      for (final m in modules)
        if (m.place == place) m.child,
  ];
}
