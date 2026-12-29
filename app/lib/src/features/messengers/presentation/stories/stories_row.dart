import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/near_end.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../data/place_reads.dart';
import '../../data/stories_seen.dart';
import '../found/place_actions.dart';
import 'story_rings.dart';
import 'story_viewer.dart';

/// Whose stories there are, on top of the chats: the new ones first, each with the badge of its network. Every network
/// that names `stories` among its places is in it. Without a story there is no row.
class StoriesRow extends ConsumerStatefulWidget {
  const StoriesRow({super.key});

  @override
  ConsumerState<StoriesRow> createState() => _StoriesRowState();
}

class _StoriesRowState extends ConsumerState<StoriesRow> {
  static final _place = placeProvider(Places.stories);

  /// A look older than this is taken again when the person comes back to the app.
  static const _old = Duration(minutes: 15);

  late final _life = AppLifecycleListener(onShow: () => unawaited(ref.read(_place.notifier).freshen(_old)));

  @override
  void initState() {
    super.initState();
    _life;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(ref.read(_place.notifier).ask());
    });
  }

  @override
  void dispose() {
    _life.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final seen = ref.watch(storiesSeenProvider);
    final all = ref.watch(_place).items;
    final rings = [...all.where((f) => isFresh(f, seen)), ...all.where((f) => !isFresh(f, seen))];
    final actions = ref.watch(placeActionsProvider);
    return AnimatedSize(
      duration: context.motion(220),
      curve: Curves.easeOutCubic,
      alignment: Alignment.topCenter,
      child: rings.isEmpty || actions == null
          ? const SizedBox(width: double.infinity)
          : NearEnd(
              axis: Axis.horizontal,
              fill: true,
              onNear: () => unawaited(ref.read(_place.notifier).more()),
              child: StoryRings(
                key: const ValueKey('stories'),
                rings: rings,
                api: actions.search.repo.api,
                fresh: {
                  for (final f in rings)
                    if (isFresh(f, seen)) storyKey(f),
                },
                onOpen: (i) => unawaited(openStories(context, rings, i, actions)),
              ),
            ),
    );
  }
}
