import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../chat_panel.dart';
import '../network_mark.dart';
import '../reels/reels_page.dart';
import '../stories/story_viewer.dart';
import 'found_actions.dart';
import 'place_actions.dart';

/// Something [network] shows, at its address. What opens it hands over what it
/// has as `known`; a link has only the address, and the network is asked.

/// The page of something found: [builder] draws it.
class FoundPlace extends StatefulWidget {
  const FoundPlace({
    super.key,
    required this.network,
    required this.kind,
    required this.id,
    this.login = '',
    this.known,
    required this.builder,
  });

  final String network, kind, id, login;
  final Object? known;
  final Widget Function(FoundAt found, FoundActions actions) builder;

  @override
  State<FoundPlace> createState() => _FoundPlaceState();
}

class _FoundPlaceState extends State<FoundPlace> {
  late final _known = widget.known is FoundHere ? widget.known! as FoundHere : null;

  /// The same one as long as the page is open: what was read hangs on it.
  FoundAt? _found;

  @override
  Widget build(BuildContext context) => switch (_known) {
    (:final found, :final actions) => widget.builder(found, actions),
    null => _Asked(
      network: widget.network,
      login: widget.login,
      builder: (source, actions) => widget.builder(
        _found ??= FoundAt(source, Found(kind: widget.kind, id: widget.id, title: '', open: 'page')),
        actions,
      ),
    ),
  };
}

/// The short videos, on the one [id] of [network] where the address names one.
class ReelsPlace extends ConsumerStatefulWidget {
  const ReelsPlace({super.key, this.network = '', this.id = '', this.login = '', this.known, required this.onMove});

  final String network, id, login;
  final Object? known;

  /// The address of the one that is shown now.
  final ValueChanged<String> onMove;

  @override
  ConsumerState<ReelsPlace> createState() => _ReelsPlaceState();
}

class _ReelsPlaceState extends ConsumerState<ReelsPlace> {
  late final _known = widget.known is ReelsHere ? widget.known! as ReelsHere : null;

  // Where it was opened: the address goes on from there.
  late final _network = widget.network, _id = widget.id;
  Future<FoundAt?>? _start;

  /// The video itself; without one that can still be read, the others show.
  Future<FoundAt?> _read(FindSource source, FoundActions actions) async {
    try {
      final page = await actions.search.finder.foundPage(source.platform, source.login, _id);
      return page.about == null ? null : FoundAt(source, page.about!);
    } catch (_) {
      return null;
    }
  }

  Widget _reels(FoundActions actions, {FoundAt? start}) =>
      ReelsPage(actions: actions, start: start, onReel: (reel) => widget.onMove(actions.reelAddress(reel)));

  @override
  Widget build(BuildContext context) {
    if (_known case (:final start, :final actions)) return _reels(actions, start: start);
    if (_id.isEmpty) {
      final actions = ref.watch(placeActionsProvider);
      return actions == null ? ChatWait(error: context.l10n.messengersAreNotAvailableOnThis) : _reels(actions);
    }
    return _Asked(
      network: _network,
      login: widget.login,
      builder: (source, actions) => FutureBuilder(
        future: _start ??= _read(source, actions),
        builder: (context, read) => read.connectionState == ConnectionState.done
            ? _reels(actions, start: read.data)
            : const ColoredBox(
                color: Colors.black,
                child: Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4)),
              ),
      ),
    );
  }
}

/// The stories [id] of [network], and those that were beside them.
class StoriesPlace extends StatefulWidget {
  const StoriesPlace({
    super.key,
    required this.network,
    required this.id,
    this.login = '',
    this.known,
    required this.onMove,
  });

  final String network, id, login;
  final Object? known;

  /// The address of the ones that are shown now.
  final ValueChanged<String> onMove;

  @override
  State<StoriesPlace> createState() => _StoriesPlaceState();
}

class _StoriesPlaceState extends State<StoriesPlace> {
  late final _known = widget.known is StoriesHere ? widget.known! as StoriesHere : null;
  late final _id = widget.id;
  List<FoundAt>? _rings;

  @override
  Widget build(BuildContext context) => switch (_known) {
    (:final rings, :final first, :final actions, :final atHome) => _viewer(rings, first, actions, atHome),
    null => _Asked(
      network: widget.network,
      login: widget.login,
      builder: (source, actions) => _viewer(
        _rings ??= [FoundAt(source, Found(kind: FindKinds.stories, id: _id, title: '', open: 'page'))],
        0,
        actions,
        false,
      ),
    ),
  };

  Widget _viewer(List<FoundAt> rings, int first, FoundActions actions, bool atHome) => StoryViewer(
    rings: rings,
    first: first,
    actions: actions,
    atHome: atHome,
    onRing: (ring) => widget.onMove(actions.storyAddress(ring)),
  );
}

/// Finds out which account of the person a page of [network] is asked from.
class _Asked extends ConsumerWidget {
  const _Asked({required this.network, required this.login, required this.builder});

  final String network, login;
  final Widget Function(FindSource source, FoundActions actions) builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.watch(placeActionsProvider);
    if (actions == null) return ChatWait(error: context.l10n.messengersAreNotAvailableOnThis);
    final provider = findSourceProvider((network: network, login: login)), read = ref.watch(provider);
    if (read.value case final source?) return builder(source, actions);
    final net = networkName(network);
    return ChatWait(
      error:
          read.error ??
          (read.isLoading
              ? null
              : inlineText(
                  context,
                  'Connect your $net account to see this.',
                  'برای دیدن این صفحه حساب $net خود را وصل کنید.',
                )),
      onRetry: () => ref.invalidate(provider),
    );
  }
}
