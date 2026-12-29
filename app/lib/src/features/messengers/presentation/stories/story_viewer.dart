import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/layout/breakpoints.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_shape.dart';
import '../../../../design/widgets/corner_clip.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../shared/media/clip_player.dart';
import '../../data/found_reads.dart';
import '../../data/stories_seen.dart';
import '../found/found_actions.dart';
import '../found/found_sheets.dart';
import '../found/picture_post.dart';
import '../on_video.dart';
import '../row_avatar.dart';
import 'story_rings.dart';

/// Opens the stories of [rings], on the one at [at]; the others follow it. [atHome]: they were opened from the page of
/// who told them, so that is where their name leads back to.
Future<void> openStories(
  BuildContext context,
  List<FoundAt> rings,
  int at,
  FoundActions actions, {
  bool atHome = false,
}) async {
  final to = await Navigator.of(context, rootNavigator: true).push<FoundAt>(
    PageRouteBuilder<FoundAt>(
      opaque: false,
      pageBuilder: (_, _, _) => StoryViewer(rings: rings, first: at, actions: actions, atHome: atHome),
      transitionDuration: context.motion(200),
      reverseTransitionDuration: context.motion(160),
      transitionsBuilder: (_, a, _, child) => FadeTransition(
        opacity: a,
        child: ScaleTransition(scale: Tween(begin: .94, end: 1.0).animate(a), child: child),
      ),
    ),
  );
  if (to != null && context.mounted) await actions.go(context, to);
}

/// Stories, one after the other: a tap at the page's end goes on, at its start back; holding stops, pulling down closes.
/// Nobody is told that they were looked at.
class StoryViewer extends ConsumerStatefulWidget {
  const StoryViewer({super.key, required this.rings, required this.first, required this.actions, this.atHome = false});
  final List<FoundAt> rings;
  final int first;
  final FoundActions actions;
  final bool atHome;

  @override
  ConsumerState<StoryViewer> createState() => _StoryViewerState();
}

class _StoryViewerState extends ConsumerState<StoryViewer> {
  late final _pages = PageController(initialPage: widget.first);
  late final _life = AppLifecycleListener(onHide: () => _away(true), onShow: () => _away(false));
  late int _at = widget.first;
  final _open = <int, GlobalKey<_TellerState>>{};
  bool _hidden = false;

  /// How far the page was pulled down.
  double _down = 0;

  void _away(bool now) => mounted ? setState(() => _hidden = now) : null;

  @override
  void initState() {
    super.initState();
    _life;
  }

  @override
  void dispose() {
    _life.dispose();
    _pages.dispose();
    super.dispose();
  }

  _TellerState? get _now => _open[_at]?.currentState;

  void _close() => unawaited(Navigator.maybePop(context));

  /// To who told them. Someone of a messenger is met in their chat, which opens where these stories were opened.
  void _owner(FoundAt f) {
    if (widget.atHome) return _close();
    if (f.hit.chatId.isNotEmpty) return Navigator.of(context).pop(f);
    unawaited(widget.actions.openAuthor(context, f));
  }

  /// To the stories of the next person, or of the one before; past the last one the page closes.
  void _person(int by) {
    final to = _at + by;
    if (to >= widget.rings.length) return _close();
    if (to < 0) return;
    unawaited(
      _pages.animateToPage(
        to,
        duration: context.motion(260) + const Duration(milliseconds: 1),
        curve: Curves.easeOutCubic,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final wide = MediaQuery.sizeOf(context).width >= Breakpoints.compact;
    final rtl = Directionality.of(context) == TextDirection.rtl;
    final here = (ModalRoute.isCurrentOf(context) ?? true) && !_hidden && _down == 0;
    final pages = PageView.builder(
      controller: _pages,
      itemCount: widget.rings.length,
      onPageChanged: (i) => setState(() => _at = i),
      itemBuilder: (context, i) => _Teller(
        key: _open.putIfAbsent(i, GlobalKey<_TellerState>.new),
        ring: widget.rings[i],
        actions: widget.actions,
        playing: here && i == _at,
        onPast: () => _person(1),
        onBefore: () => _person(-1),
        onClose: _close,
        onOwner: () => _owner(widget.rings[i]),
      ),
    );
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: CallbackShortcuts(
        bindings: {
          SingleActivator(rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight): () => _now?.step(1),
          SingleActivator(rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft): () => _now?.step(-1),
          const SingleActivator(LogicalKeyboardKey.escape): _close,
        },
        child: Focus(
          autofocus: true,
          child: GestureDetector(
            onVerticalDragUpdate: (d) => setState(() => _down = math.max(0, _down + d.delta.dy)),
            onVerticalDragCancel: () => setState(() => _down = 0),
            onVerticalDragEnd: (d) {
              if (_down > 120 || d.velocity.pixelsPerSecond.dy > 700) return _close();
              setState(() => _down = 0);
            },
            child: Scaffold(
              backgroundColor: Colors.black.withValues(alpha: wide ? .92 : (1 - _down / 600).clamp(.4, 1)),
              body: Transform.translate(
                offset: Offset(0, _down),
                child: !wide
                    ? SafeArea(child: pages)
                    : Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        spacing: context.space(16),
                        children: [
                          OnVideoButton(
                            icon: AppIcons.chevronBack,
                            label: inlineText(context, 'Back', 'قبلی'),
                            onTap: () => _now?.step(-1),
                          ),
                          Flexible(
                            child: Padding(
                              padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
                              child: AspectRatio(
                                aspectRatio: 9 / 16,
                                child: CornerClip(corners: context.corners(AppShape.inner), child: pages),
                              ),
                            ),
                          ),
                          OnVideoButton(
                            icon: AppIcons.chevronForward,
                            label: inlineText(context, 'Next', 'بعدی'),
                            onTap: () => _now?.step(1),
                          ),
                        ],
                      ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The stories of one person.
class _Teller extends ConsumerStatefulWidget {
  const _Teller({
    super.key,
    required this.ring,
    required this.actions,
    required this.playing,
    required this.onPast,
    required this.onBefore,
    required this.onClose,
    required this.onOwner,
  });
  final FoundAt ring;
  final FoundActions actions;
  final bool playing;

  /// After the last story, and before the first.
  final VoidCallback onPast, onBefore, onClose, onOwner;

  @override
  ConsumerState<_Teller> createState() => _TellerState();
}

class _TellerState extends ConsumerState<_Teller> with SingleTickerProviderStateMixin {
  /// How long a picture stays.
  static const _look = Duration(seconds: 5);

  late final _reads = foundPageProvider((finder: widget.actions.search.finder, found: widget.ring));
  late final _time =
      AnimationController(
        vsync: this,
        duration: _look,
        // It counts time, it does not move anything: it runs for those who ask for less movement too.
        animationBehavior: AnimationBehavior.preserve,
      )..addStatusListener((s) {
        if (s == AnimationStatus.completed) step(1);
      });
  final _moved = ValueNotifier<double>(0);

  /// Which story is shown; -1 until they are read.
  int _at = -1;
  bool _held = false;

  /// The picture on screen is there: only then does its time run.
  bool _shown = false;

  MessengerApi get _api => widget.actions.search.repo.api;
  List<Found> get _items => [
    for (final h in ref.read(_reads).list.hits)
      if (h.medias.isNotEmpty) h,
  ];

  @override
  void initState() {
    super.initState();
    _time.addListener(() => _moved.value = _time.value);
    ref.listenManual(_reads, (_, now) {
      if (now.page != null) _begin();
    }, fireImmediately: true);
  }

  @override
  void didUpdateWidget(_Teller old) {
    super.didUpdateWidget(old);
    if (old.playing == widget.playing) return;
    if (widget.playing) _saw();
    _run();
  }

  @override
  void dispose() {
    _time.dispose();
    _moved.dispose();
    super.dispose();
  }

  /// Starts at the first story the person has not seen.
  void _begin() {
    if (_at >= 0) return;
    final items = _items;
    if (items.isEmpty) return;
    final seen = ref.read(storiesSeenProvider)[storyKey(widget.ring)] ?? 0;
    // A network that knows which of them were seen elsewhere says so of each.
    final told = items.any((h) => h.fresh);
    final next = items.indexWhere((h) => (h.message?.ts ?? 0) > seen && (h.fresh || !told));
    _at = next < 0 ? 0 : next;
    if (widget.playing) unawaited(Future.microtask(_saw));
    if (mounted) setState(() {});
  }

  void _saw() {
    if (!mounted || _at < 0 || !widget.playing) return;
    unawaited(ref.read(storiesSeenProvider.notifier).saw(widget.ring, _items[_at].message?.ts ?? 0));
  }

  /// The video on screen would not play: its still stays as long as a picture does.
  bool _broken = false;

  bool get _video => _at >= 0 && !_broken && _items[_at].medias.first.isVideo;

  bool get _plays => widget.playing && !_held;

  /// Whether the next story comes by itself. A person who listens to the page goes on by hand.
  bool get _alone => !MediaQuery.accessibleNavigationOf(context);

  void _run() {
    if (_at < 0 || _video) return;
    _plays && _alone && _shown ? unawaited(_time.forward()) : _time.stop();
  }

  void step(int by) {
    final to = _at + by;
    if (_at < 0 || to >= _items.length) return by > 0 ? widget.onPast() : widget.onBefore();
    if (to < 0) return widget.onBefore();
    _time.reset();
    _moved.value = 0;
    setState(() {
      _at = to;
      _shown = _broken = false;
    });
    _saw();
  }

  void _hold(bool on) {
    setState(() => _held = on);
    _run();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_reads), items = _items;
    final here = _at >= 0 && _at < items.length ? items[_at] : null;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (here != null)
            _story(context, here)
          else if (state.error.isNotEmpty || state.page != null)
            _failed(context, state)
          else
            const Center(child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2.4)),
          if (here != null) _taps(context),
          const IgnorePointer(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment(0, -.6),
                  colors: [Colors.black54, Colors.transparent],
                ),
              ),
            ),
          ),
          AnimatedOpacity(
            // Holding a story shows it alone.
            opacity: _held ? 0 : 1,
            duration: context.motion(140),
            child: Align(alignment: Alignment.topCenter, child: _head(context, items.length, here)),
          ),
          if (here?.message case final m? when m.body.trim().isNotEmpty)
            Align(
              alignment: Alignment.bottomCenter,
              child: Container(
                width: double.infinity,
                color: Colors.black54,
                padding: context.insets(const EdgeInsets.all(14)),
                child: PostWords(
                  message: m,
                  lines: 2,
                  color: Colors.white,
                  onLink: (url) => unawaited(widget.actions.link(context, url)),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _story(BuildContext context, Found h) {
    final m = h.medias.first;
    final still = m.still.isEmpty ? '' : _api.mediaUrl(m.isVideo ? m.still : m.url) ?? '';
    final picture = still.isEmpty
        ? null
        : FoundPicture(url: still, cacheWidth: 1080, fit: BoxFit.contain, onShown: _pictured);
    return KeyedSubtree(
      key: ValueKey(h.id),
      child: SensitiveCover(
        covered: h.sensitive,
        child: m.isVideo
            ? ClipPlayer(
                url: _api.mediaUrl(m.url) ?? '',
                still: picture,
                playing: _plays,
                muted: ref.watch(clipMutedProvider),
                fit: BoxFit.contain,
                onMoved: (at) => _moved.value = at,
                onEnd: () => _alone ? step(1) : null,
                onFailed: () {
                  setState(() => _broken = _shown = true);
                  _run();
                },
              )
            : picture ?? const SizedBox.expand(),
      ),
    );
  }

  void _pictured() {
    if (_shown || !mounted) return;
    _shown = true;
    _run();
  }

  Widget _taps(BuildContext context) {
    Widget side(int flex, String key, String label, int by) => Expanded(
      flex: flex,
      child: Semantics(
        button: true,
        label: label,
        child: GestureDetector(
          key: ValueKey(key),
          behavior: HitTestBehavior.opaque,
          onTap: () => step(by),
          onLongPressStart: (_) => _hold(true),
          onLongPressEnd: (_) => _hold(false),
          onLongPressCancel: () => _held ? _hold(false) : null,
        ),
      ),
    );
    return Row(
      children: [
        side(3, 'story-back', inlineText(context, 'Back', 'قبلی'), -1),
        side(7, 'story-next', inlineText(context, 'Next', 'بعدی'), 1),
      ],
    );
  }

  Widget _head(BuildContext context, int count, Found? here) {
    final r = widget.ring, h = r.hit;
    final ts = here?.message?.ts ?? 0;
    // Kept stories have a name of their own, and nobody to go to.
    final owner = h.author.isNotEmpty, title = storyTitle(context, h);
    return Padding(
      padding: context.insets(const EdgeInsets.fromLTRB(8, 8, 8, 0)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              for (var i = 0; i < count; i++)
                Expanded(
                  child: Padding(
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 1.5)),
                    child: CornerClip(
                      corners: context.corners(2),
                      child: ValueListenableBuilder(
                        valueListenable: _moved,
                        builder: (context, at, _) => OnVideoLine(i < _at ? 1 : (i == _at ? at : 0)),
                      ),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: context.space(4)),
          Row(
            children: [
              Expanded(
                child: InkWell(
                  key: const ValueKey('story-owner'),
                  onTap: owner ? widget.onOwner : null,
                  customBorder: context.style.shapeOf(context.corners(AppShape.control)),
                  child: Padding(
                    padding: context.insets(const EdgeInsets.all(6)),
                    child: Row(
                      children: [
                        RowAvatar(
                          name: title,
                          url: h.avatar.isEmpty ? null : _api.mediaUrl(h.avatar),
                          network: r.source.platform,
                          size: 36,
                        ),
                        SizedBox(width: context.space(10)),
                        Flexible(
                          child: Text(
                            title,
                            textDirection: textDirectionOf(title),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: context.text.body,
                              fontWeight: context.weight(700),
                            ),
                          ),
                        ),
                        if (ts > 0) ...[
                          SizedBox(width: context.space(8)),
                          Text(
                            foundWhen(context, ts),
                            style: TextStyle(color: Colors.white70, fontSize: context.text.label),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
              if (_video)
                OnVideoButton(
                  icon: ref.watch(clipMutedProvider) ? AppIcons.volumeX : AppIcons.volume2,
                  label: ref.watch(clipMutedProvider) ? context.l10n.unmute : context.l10n.mute,
                  onTap: ref.read(clipMutedProvider.notifier).toggle,
                ),
              OnVideoButton(
                key: const ValueKey('story-close'),
                icon: AppIcons.close,
                label: context.l10n.close,
                onTap: widget.onClose,
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _failed(BuildContext context, FoundPageState state) => Center(
    child: Padding(
      padding: context.insets(const EdgeInsets.all(32)),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            state.error.isEmpty
                ? inlineText(context, 'These stories are gone.', 'این استوری‌ها دیگر نیستند.')
                : errorText(state.error),
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.white, fontSize: context.text.body, height: 1.55),
          ),
          TextButton(
            style: TextButton.styleFrom(foregroundColor: Colors.white),
            onPressed: state.error.isEmpty ? widget.onPast : () => unawaited(ref.read(_reads.notifier).retry()),
            child: Text(state.error.isEmpty ? inlineText(context, 'Next', 'بعدی') : context.l10n.tryAgain),
          ),
        ],
      ),
    ),
  );
}
