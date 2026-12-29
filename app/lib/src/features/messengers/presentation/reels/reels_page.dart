import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../design/layout/breakpoints.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/media/clip_player.dart';
import '../../data/place_reads.dart';
import '../found/found_actions.dart';
import '../on_video.dart';
import 'reel_view.dart';

/// Opens the short videos of the person's networks, on [start] when a tap on that one led here.
Future<void> openReels(BuildContext context, FoundActions actions, {FoundAt? start}) =>
    Navigator.of(context, rootNavigator: true).push<void>(
      PageRouteBuilder<void>(
        pageBuilder: (_, _, _) => ReelsPage(actions: actions, start: start),
        transitionDuration: context.motion(200),
        reverseTransitionDuration: context.motion(160),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );

/// Short videos one above the other, each filling the page and playing by itself: the one page of its kind, for every
/// network that names `reels` among its places. Several networks take turns.
class ReelsPage extends ConsumerStatefulWidget {
  const ReelsPage({super.key, required this.actions, this.start});
  final FoundActions actions;
  final FoundAt? start;

  @override
  ConsumerState<ReelsPage> createState() => _ReelsPageState();
}

class _ReelsPageState extends ConsumerState<ReelsPage> {
  static final _place = placeProvider(Places.reels);

  /// How many reels before the last one more are asked for.
  static const _ahead = 4;

  final _pages = PageController();
  late final _life = AppLifecycleListener(onHide: () => _away(true), onShow: () => _away(false));
  int _at = 0;
  bool _hidden = false;

  void _away(bool now) => mounted ? setState(() => _hidden = now) : null;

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
    _pages.dispose();
    super.dispose();
  }

  List<FoundAt> _all(PlaceState state) => [
    ?widget.start,
    for (final f in state.items)
      if (f.hit.medias.any((m) => m.isVideo) &&
          !(f.hit.id == widget.start?.hit.id && f.source.key == widget.start?.source.key))
        f,
  ];

  void _go(int by) {
    if (!_pages.hasClients) return;
    unawaited(
      _pages.animateToPage(
        _at + by,
        duration: context.motion(260) + const Duration(milliseconds: 1),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_place), all = _all(state);
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.compact;
    // Something over the page (comments, a profile) or the app out of sight: nothing plays unseen.
    final here = (ModalRoute.isCurrentOf(context) ?? true) && !_hidden;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.arrowDown): () => _go(1),
          const SingleActivator(LogicalKeyboardKey.arrowUp): () => _go(-1),
          const SingleActivator(LogicalKeyboardKey.keyM): ref.read(clipMutedProvider.notifier).toggle,
          const SingleActivator(LogicalKeyboardKey.escape): () => unawaited(Navigator.maybePop(context)),
        },
        child: Focus(
          autofocus: true,
          child: Scaffold(
            backgroundColor: Colors.black,
            body: Stack(
              fit: StackFit.expand,
              children: [
                Positioned.fill(
                  child: all.isEmpty
                      ? _nothing(context, state)
                      : PageView.builder(
                          key: const ValueKey('reels'),
                          controller: _pages,
                          scrollDirection: Axis.vertical,
                          // The next one is read while this one plays.
                          allowImplicitScrolling: true,
                          itemCount: all.length,
                          onPageChanged: (i) {
                            setState(() => _at = i);
                            if (i >= all.length - _ahead) unawaited(ref.read(_place.notifier).more());
                          },
                          itemBuilder: (context, i) => _frame(
                            context,
                            wide: wide,
                            child: ReelView(
                              key: ValueKey('reel-${all[i].source.key}-${all[i].hit.id}'),
                              found: all[i],
                              actions: widget.actions,
                              playing: here && i == _at,
                              wide: wide,
                            ),
                          ),
                        ),
                ),
                Align(
                  alignment: Alignment.topCenter,
                  child: SafeArea(child: _top(context)),
                ),
                if (wide && all.length > 1)
                  PositionedDirectional(
                    end: 24,
                    top: 0,
                    bottom: 0,
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      spacing: context.space(12),
                      children: [
                        OnVideoButton(
                          icon: AppIcons.chevronUp,
                          label: inlineText(context, 'Back', 'قبلی'),
                          onTap: _at > 0 ? () => _go(-1) : null,
                        ),
                        OnVideoButton(
                          icon: AppIcons.chevronDown,
                          label: inlineText(context, 'Next', 'بعدی'),
                          onTap: _at < all.length - 1 ? () => _go(1) : null,
                        ),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// On a wide window a reel keeps the shape of a phone.
  Widget _frame(BuildContext context, {required bool wide, required Widget child}) {
    if (!wide) return child;
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
        child: LayoutBuilder(
          builder: (context, box) => SizedBox(
            // The column of buttons stands beside the video.
            width: math.min(box.maxWidth, box.maxHeight * 9 / 16 + 2 * ReelView.side),
            child: child,
          ),
        ),
      ),
    );
  }

  Widget _top(BuildContext context) {
    final muted = ref.watch(clipMutedProvider);
    return Padding(
      padding: context.insets(const EdgeInsets.all(8)),
      child: Row(
        children: [
          OnVideoButton(
            icon: AppIcons.chevronBack,
            label: MaterialLocalizations.of(context).backButtonTooltip,
            onTap: () => unawaited(Navigator.maybePop(context)),
          ),
          SizedBox(width: context.space(8)),
          Expanded(
            child: Text(
              inlineText(context, 'Reels', 'ریلز'),
              style: TextStyle(color: Colors.white, fontSize: context.text.heading, fontWeight: context.weight(700)),
            ),
          ),
          OnVideoButton(
            key: const ValueKey('reels-sound'),
            icon: muted ? AppIcons.volumeX : AppIcons.volume2,
            label: muted ? context.l10n.unmute : context.l10n.mute,
            onTap: ref.read(clipMutedProvider.notifier).toggle,
          ),
        ],
      ),
    );
  }

  Widget _nothing(BuildContext context, PlaceState state) {
    if (state.waiting) return const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4));
    final failed = state.failed;
    return Center(
      child: Padding(
        padding: context.insets(const EdgeInsets.all(32)),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(AppIcons.clapperboard, size: context.iconSize(36), color: Colors.white70),
            SizedBox(height: context.space(12)),
            Text(
              failed.isNotEmpty
                  ? errorText(failed.first.error)
                  : inlineText(context, 'No reels to show now.', 'فعلاً ریلزی برای نمایش نیست.'),
              textAlign: TextAlign.center,
              style: TextStyle(color: Colors.white, fontSize: context.text.body, height: 1.55),
            ),
            if (failed.isNotEmpty)
              TextButton(
                style: TextButton.styleFrom(foregroundColor: Colors.white),
                onPressed: () => unawaited(ref.read(_place.notifier).retry()),
                child: Text(context.l10n.tryAgain),
              ),
          ],
        ),
      ),
    );
  }
}
