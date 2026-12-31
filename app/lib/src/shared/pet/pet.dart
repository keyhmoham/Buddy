import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/brand/brand.dart';
import '../../design/theme/app_settings.dart';
import '../../design/theme/style_context.dart';
import '../brand/tooti_bird.dart';
import 'parrot_painter.dart';
import 'pet_look.dart';

/// How the creature feels; it moves as the mood says. Ported one to one from
/// the Expo client's `ui/pet/Pet.tsx`.
///
/// idle (breathes, blinks), working (quick and busy), thinking (looks around),
/// asking (tilts its head: it needs you), sleeping (eyes shut), happy (hops).
enum PetMood { idle, working, thinking, asking, sleeping, happy }

class _Motion {
  const _Motion(this.bob, this.bobMs, this.sway, this.swayMs, this.tilt, this.look, this.hop);
  final double bob;
  final int bobMs;
  final double sway;
  final int swayMs;
  final double tilt;
  final double look;
  final double hop;
}

const _motion = <PetMood, _Motion>{
  PetMood.idle: _Motion(0.022, 2600, 6, 3200, 0, 0, 0),
  PetMood.working: _Motion(0.04, 480, 14, 420, 0, 0, 0),
  PetMood.thinking: _Motion(0.018, 2200, 8, 2400, 0, 0.07, 0),
  PetMood.asking: _Motion(0.02, 1600, 10, 1400, 9, 0, 0),
  PetMood.sleeping: _Motion(0.03, 3600, 3, 4200, 0, 0, 0),
  PetMood.happy: _Motion(0.01, 900, 14, 600, 0, 0, 0.13),
};

const _bubble = <PetMood, String>{
  PetMood.working: '…',
  PetMood.thinking: '…',
  PetMood.asking: '?',
  PetMood.sleeping: 'z',
};

double _lerp(double a, double b, double t) => a + (b - a) * t;

/// How the head is held, in degrees, moving or not.
const _headTilt = <PetMood, double>{
  PetMood.idle: 0,
  PetMood.working: 0,
  PetMood.thinking: -9,
  PetMood.asking: 13,
  PetMood.sleeping: 8,
  PetMood.happy: -6,
};

/// A small living parrot, painted so it is the same on every platform: the presence layer for an agent or for Decillion itself.
class Pet extends StatefulWidget {
  const Pet({
    super.key,
    this.size = 64,
    this.mood = PetMood.idle,
    this.look,
    this.animated = true,
    this.onPress,
    this.interactive = false,
    this.semanticLabel,
    this.framed = false,
  });

  final double size;
  final PetMood mood;

  /// An agent's parrot; without one, the logo's bird in the accent.
  final PetLook? look;

  /// Still (a list full of them should not all move).
  final bool animated;

  /// Whether any creature moves. Tests switch it off so that a screen with
  /// one on it can still settle.
  static bool motionEnabled = true;

  final VoidCallback? onPress;

  /// A tap makes it happy for a moment.
  final bool interactive;
  final String? semanticLabel;

  /// A disc around it cuts it to shape.
  final bool framed;

  /// Under this it shows the head alone, which is what can still be told apart.
  static const headOnlyBelow = 34.0;

  @override
  State<Pet> createState() => _PetState();
}

class _PetState extends State<Pet> with TickerProviderStateMixin {
  // Each loop runs 0→1→0 with a sine in-out, like the Expo client's `loop`.
  late final AnimationController _bob = _loopController();
  late final AnimationController _sway = _loopController();
  late final AnimationController _tilt = _loopController();
  late final AnimationController _look = _loopController();
  late final AnimationController _bubbleC = _loopController();
  late final AnimationController _hop = AnimationController(vsync: this, duration: const Duration(milliseconds: 820));
  late final AnimationController _blink = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: 0,
  );
  Timer? _blinkTimer;
  Timer? _pokeTimer;
  bool _poked = false;
  bool _reduceMotion = false;

  /// Still when asked to be (a list), when the system asks for less motion,
  /// or when motion is off altogether.
  bool get _animated => widget.animated && Pet.motionEnabled && !_reduceMotion;

  AnimationController _loopController() =>
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1000));

  PetMood get _shown => _poked ? PetMood.happy : widget.mood;

  @override
  void initState() {
    super.initState();
    _restart();
    _scheduleBlink(first: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce != _reduceMotion) {
      _reduceMotion = reduce;
      _restart();
      _scheduleBlink(first: true);
    }
  }

  @override
  void didUpdateWidget(covariant Pet old) {
    super.didUpdateWidget(old);
    if (old.mood != widget.mood || old.animated != widget.animated) {
      _restart();
      _scheduleBlink(first: true);
    }
  }

  void _stopLoops() {
    for (final c in [_bob, _sway, _tilt, _look, _bubbleC, _hop]) {
      c.stop();
    }
    _look.value = .5;
    _tilt.value = .5;
    _hop.value = 0;
    _bubbleC.value = 0;
  }

  void _loop(AnimationController c, int ms) {
    c.duration = Duration(milliseconds: ms ~/ 2);
    c.repeat(reverse: true);
  }

  void _restart() {
    _stopLoops();
    if (!_animated) return;
    final shown = _shown;
    final m = _motion[shown]!;
    _loop(_bob, m.bobMs);
    _loop(_sway, m.swayMs);
    if (m.tilt != 0) _loop(_tilt, 1800);
    if (m.look != 0) _loop(_look, 2600);
    if (m.hop != 0) _hop.repeat();
    if (_bubble[shown] != null) _loop(_bubbleC, 1400);
  }

  // Blinking: now and then, never when asleep (eyes are shut then).
  void _scheduleBlink({bool first = false}) {
    _blinkTimer?.cancel();
    if (!_animated || _shown == PetMood.sleeping) return;
    final wait = first ? const Duration(milliseconds: 900) : Duration(milliseconds: 2200 + math.Random().nextInt(2600));
    _blinkTimer = Timer(wait, () {
      if (!mounted) return;
      _blink.forward(from: 0).whenComplete(() {
        if (mounted) _scheduleBlink();
      });
    });
  }

  void _poke() {
    if (!kIsWeb && defaultTargetPlatform == TargetPlatform.iOS) {
      HapticFeedback.lightImpact();
    }
    setState(() => _poked = true);
    _restart();
    _scheduleBlink(first: true);
    _pokeTimer?.cancel();
    _pokeTimer = Timer(const Duration(milliseconds: 1500), () {
      if (!mounted) return;
      setState(() => _poked = false);
      _restart();
      _scheduleBlink(first: true);
    });
  }

  @override
  void dispose() {
    _blinkTimer?.cancel();
    _pokeTimer?.cancel();
    for (final c in [_bob, _sway, _tilt, _look, _bubbleC, _hop, _blink]) {
      c.dispose();
    }
    super.dispose();
  }

  /// 1 → 0.08 in 70 ms, then back to 1 in 110 ms.
  double get _blinkScale {
    const cut = 70 / 180;
    final t = _blink.value;
    if (t <= 0) return 1;
    if (t < cut) {
      return _lerp(1, .08, Curves.easeInOut.transform(t / cut));
    }
    return _lerp(.08, 1, Curves.easeInOut.transform((t - cut) / (1 - cut)));
  }

  /// Up in 200 ms (ease out), down in 260 ms (ease in), rest for 360 ms.
  double get _hopValue {
    final ms = _hop.value * 820;
    if (ms < 200) return Curves.easeOutQuad.transform(ms / 200);
    if (ms < 460) return 1 - Curves.easeInQuad.transform((ms - 200) / 260);
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final accent = AppSettingsScope.maybeOf(context)?.accent ?? scheme.primary;
    final shown = _shown;
    final m = _motion[shown]!;
    final u = widget.size;
    final look = widget.look;
    final asleep = shown == PetMood.sleeping;
    final happy = shown == PetMood.happy;
    final small = u < Pet.headOnlyBelow;
    final text = _bubble[shown];
    final tappable = widget.onPress != null || widget.interactive;

    Widget creature = Semantics(
      container: true,
      image: !tappable,
      button: tappable,
      label: widget.semanticLabel ?? Brand.name,
      child: ExcludeSemantics(
        child: SizedBox(
          width: u,
          height: u,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              AnimatedBuilder(
                animation: Listenable.merge([_bob, _sway, _tilt, _look, _hop, _blink]),
                builder: (context, _) {
                  final moving = _animated;
                  final bob = _bob.value;
                  final sway = moving ? -1 + 2 * _sway.value : 0.0;
                  final tilt = -1 + 2 * _tilt.value;
                  final lookV = -1 + 2 * _look.value;
                  final head = _headTilt[shown]! + (moving && m.tilt != 0 ? tilt * m.tilt * .45 : 0);
                  final beak = shown == PetMood.working
                      ? (moving ? bob : 1.0)
                      : happy
                      ? 1.0
                      : 0.0;
                  return Transform.translate(
                    offset: Offset(0, -u * m.hop * _hopValue + _lerp(0, -u * m.bob, bob)),
                    child: Transform.scale(
                      alignment: Alignment.bottomCenter,
                      scaleX: 1,
                      scaleY: _lerp(1, 1 + m.bob * .8, bob),
                      child: CustomPaint(
                        size: Size.square(u),
                        painter: look == null
                            ? _AssistantPainter(
                                colours: BirdColours.accent(accent),
                                pose: BirdPose(
                                  lid: asleep ? 1 : 1 - _blinkScale,
                                  beak: beak,
                                  look: shown == PetMood.thinking ? Offset(lookV, -1) : Offset.zero,
                                ),
                                head: head * .5,
                                small: small,
                                framed: widget.framed,
                              )
                            : ParrotPainter(
                                look: look,
                                head: head,
                                crest: sway * m.sway * .4,
                                eyeOpen: _blinkScale,
                                happy: happy,
                                asleep: asleep,
                                glance: shown == PetMood.thinking ? Offset(lookV * 1.6, -1.8) : Offset.zero,
                                beak: beak,
                                wing: sway * 8,
                                small: small,
                                framed: widget.framed,
                              ),
                      ),
                    ),
                  );
                },
              ),
              if (text != null && u >= 44)
                Positioned(
                  top: u * 0.06,
                  right: u * 0.08,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _bubbleC,
                      builder: (context, _) {
                        final b = _bubbleC.value;
                        final opacity = !_animated
                            ? 1.0
                            : b < .3
                            ? _lerp(.25, 1, b / .3)
                            : _lerp(1, .55, (b - .3) / .7);
                        return Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(0, -u * 0.05 * b),
                            child: Text(
                              text,
                              style: TextStyle(
                                fontWeight: context.weight(700),
                                fontSize: u * 0.2,
                                height: 1.1,
                                color: scheme.onSurface,
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );

    // Its frames repaint on their own layer, not the page's.
    creature = RepaintBoundary(child: creature);
    if (!tappable) return creature;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {
        _poke();
        widget.onPress?.call();
      },
      child: creature,
    );
  }
}

/// The assistant: the logo's own bird in the accent, cut as the parrots are.
class _AssistantPainter extends CustomPainter {
  const _AssistantPainter({
    required this.colours,
    required this.pose,
    required this.head,
    required this.small,
    required this.framed,
  });

  final BirdColours colours;
  final BirdPose pose;
  final double head;
  final bool small, framed;

  @override
  void paint(Canvas canvas, Size size) {
    final window = small ? const Rect.fromLTWH(10, 6, 84, 84) : parrotWindow(small: false);
    canvas
      ..save()
      ..scale(size.shortestSide / window.width)
      ..translate(-window.left, -window.top);
    if (!framed) canvas.clipPath(parrotCut(window));
    canvas
      ..translate(48, 66)
      ..rotate(head * math.pi / 180)
      ..translate(-48, -66)
      // The logo's 512 box at a fifth, where the design placed it.
      ..translate(-4, -1.8);
    BirdPainter(pose: pose, colours: colours).paint(canvas, const Size.square(102.4));
    canvas.restore();
  }

  @override
  bool shouldRepaint(_AssistantPainter o) =>
      o.colours != colours || o.pose != pose || o.head != head || o.small != small || o.framed != framed;
}
