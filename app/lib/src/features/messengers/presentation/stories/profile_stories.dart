import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/profile_parts.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../data/stories_seen.dart';
import '../found/found_actions.dart';
import 'story_rings.dart';
import 'story_viewer.dart';

/// The stories on a profile, the same for everyone and every network: a ring around the picture for what was told in the
/// last day, and a row of those that stay.
class ProfileStories {
  ProfileStories(FindSource source, List<Found> stories) : _all = [for (final s in stories) FoundAt(source, s)];
  final List<FoundAt> _all;

  FoundAt? get today => _all.where((s) => s.hit.author.isNotEmpty).firstOrNull;
  List<FoundAt> get kept => [..._all.where((s) => s.hit.author.isEmpty)];

  /// [picture] with the ring, which opens them.
  Widget around(Widget picture, {required FoundActions actions}) =>
      today == null ? picture : _Ringed(today!, actions: actions, child: picture);

  /// A row of the ones that stay.
  Widget keptRow(FoundActions actions) => _Kept(kept, actions: actions);
}

class _Ringed extends ConsumerWidget {
  const _Ringed(this.today, {required this.child, required this.actions});
  final FoundAt today;
  final Widget child;
  final FoundActions actions;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final fresh = isFresh(today, ref.watch(storiesSeenProvider));
    void open() => unawaited(openStories(context, [today], 0, actions, atHome: true));
    return Semantics(
      button: true,
      onTap: open,
      excludeSemantics: true,
      label: storiesLabel(context, today.hit, fresh: fresh),
      child: GestureDetector(
        key: const ValueKey('profile-today'),
        onTap: open,
        child: StoryRing(size: profileAvatarSize, fresh: fresh, child: child),
      ),
    );
  }
}

class _Kept extends StatelessWidget {
  const _Kept(this.kept, {required this.actions});
  final List<FoundAt> kept;
  final FoundActions actions;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: context.insets(const EdgeInsets.only(top: 16)),
      child: StoryRings(
        key: const ValueKey('profile-stories'),
        rings: kept,
        api: actions.search.repo.api,
        fresh: const {},
        badges: false,
        onOpen: (i) => unawaited(openStories(context, kept, i, actions, atHome: true)),
      ),
    );
  }
}
