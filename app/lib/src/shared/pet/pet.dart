import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/settings/app_settings.dart';
import 'pet_look.dart';

/// How the creature feels; it moves as the mood says. Ported one to one from
/// the Expo client's `ui/pet/Pet.tsx`.
///
/// idle (breathes, blinks), working (quick and busy), thinking (looks around),
/// asking (tilts its head: it needs you), sleeping (eyes shut), happy (hops).
enum PetMood { idle, working, thinking, asking, sleeping, happy }

const _leaf = Color(0xFF9BE3BC);
const _blush = Color.fromRGBO(255, 150, 140, 0.55);
const _bow = Color(0xFFFFD3E0);
const _headphone = Color(0xFF2B3440);
const _cap = Color(0xFFF2C94C);
const _capTop = Color(0xFFE0A81F);
const _santa = Color(0xFFD93A3A);
const _santaTrim = Color(0xFFFFFFFF);
const _witch = Color(0xFF3B2A5C);
const _witchBand = Color(0xFFF2994A);
const _party = Color(0xFFFF7AB6);
const _partyPom = Color(0xFFFFD84D);
const _scarf = Color(0xFFFF8A7A);
const _scarfTail = Color(0xFFE8695A);
const _bowKnot = Color(0xFFFF9DB8);
const _spot = Color.fromRGBO(255, 255, 255, 0.2);

class _Motion {
  const _Motion(
    this.bob,
    this.bobMs,
    this.sway,
    this.swayMs,
    this.tilt,
    this.look,
    this.hop,
  );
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

/// A small living creature, drawn from plain widgets so it is the same on
/// every platform: the presence layer for an agent or for Decillion itself.
class Pet extends StatefulWidget {
  const Pet({
    super.key,
    this.size = 64,
    this.mood = PetMood.idle,
    this.tint,
    this.face,
    this.look,
    this.animated = true,
    this.onPress,
    this.interactive = false,
    this.semanticLabel,
  });

  final double size;
  final PetMood mood;

  /// The body colour; its look's colour, else the app accent.
  final Color? tint;

  /// The colour of its eyes, mouth and cheeks' outline; the accent's
  /// foreground by default (for a body that is not).
  final Color? face;

  /// Its colour, topper and eyes; the default creature without one.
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
  late final AnimationController _hop = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 820),
  );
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

  AnimationController _loopController() => AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1000),
  );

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
    final wait = first
        ? const Duration(milliseconds: 900)
        : Duration(milliseconds: 2200 + math.Random().nextInt(2600));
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
    final faceColor = widget.face ?? scheme.onPrimary;
    final body =
        widget.tint ?? (look != null ? petColorOf(look.color) : accent);
    final accessory = look?.accessory ?? 'none';
    final pattern = look?.pattern ?? 'none';
    // A hat takes the place of whatever would grow on top.
    final hat =
        accessory == 'cap' ||
        accessory == 'santa' ||
        accessory == 'witch' ||
        accessory == 'party';
    final topper = hat ? 'none' : (look?.topper ?? 'sprout');
    final eyesKind = look?.eyes ?? 'round';
    final eyeW = u * (eyesKind == 'wide' ? 0.17 : 0.13);
    final eyeH =
        u *
        (eyesKind == 'wide'
            ? 0.21
            : eyesKind == 'sleepy'
            ? 0.1
            : 0.18);
    final asleep = shown == PetMood.sleeping;
    final squint = shown == PetMood.happy;
    final text = _bubble[shown];
    final tappable = widget.onPress != null || widget.interactive;

    Widget creature = Semantics(
      container: true,
      image: !tappable,
      button: tappable,
      label: widget.semanticLabel ?? 'Decillion',
      child: ExcludeSemantics(
        child: SizedBox(
          width: u,
          height: u,
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Align(
                alignment: Alignment.bottomCenter,
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    _bob,
                    _sway,
                    _tilt,
                    _look,
                    _hop,
                    _blink,
                    _bubbleC,
                  ]),
                  builder: (context, _) {
                    final bob = _bob.value;
                    final sway = -1 + 2 * _sway.value;
                    final tilt = -1 + 2 * _tilt.value;
                    final lookV = -1 + 2 * _look.value;
                    final bobY = _lerp(0, -u * m.bob, bob);
                    final squash = _lerp(1, 1 + m.bob * 1.6, bob);
                    final hopY = -u * m.hop * _hopValue;
                    final leafDeg = sway * m.sway;
                    final leafRad = leafDeg * math.pi / 180;
                    final bodyDeg = _lerp(
                      -m.tilt * 0.4,
                      m.tilt,
                      (tilt + 1) / 2,
                    );
                    final lookX = lookV * u * m.look;
                    final eyeScale = asleep
                        ? 0.1
                        : squint
                        ? 0.45
                        : _blinkScale;
                    final bowPulse = _lerp(0.96, 1.06, (sway + 1) / 2);
                    return Transform.translate(
                      offset: Offset(0, hopY),
                      child: Transform.translate(
                        offset: Offset(0, bobY),
                        child: Transform.rotate(
                          angle: bodyDeg * math.pi / 180,
                          child: Transform.scale(
                            scaleX: 1,
                            scaleY: squash,
                            child: _body(
                              u: u,
                              body: body,
                              faceColor: faceColor,
                              topper: topper,
                              accessory: accessory,
                              pattern: pattern,
                              eyeW: eyeW,
                              eyeH: eyeH,
                              eyeScale: eyeScale,
                              leafRad: leafRad,
                              bowPulse: bowPulse,
                              lookX: lookX,
                              shown: shown,
                              asleep: asleep,
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              if (text != null && u >= 44)
                Positioned(
                  top: -u * 0.04,
                  right: -u * 0.02,
                  child: IgnorePointer(
                    child: AnimatedBuilder(
                      animation: _bubbleC,
                      builder: (context, _) {
                        final b = _bubbleC.value;
                        final opacity = b < .3
                            ? _lerp(.25, 1, b / .3)
                            : _lerp(1, .55, (b - .3) / .7);
                        return Opacity(
                          opacity: opacity,
                          child: Transform.translate(
                            offset: Offset(0, -u * 0.08 * b),
                            child: Text(
                              text,
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: u * 0.26,
                                height: 1.1,
                                color: body,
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

  /// Absolutely placed inside the body, centred on the cross axis when no
  /// side is given (as React Native does for a parent that centres).
  Widget _at(double top, Widget child, {double? left, double? right}) {
    if (left == null && right == null) {
      return Positioned(
        top: top,
        left: 0,
        right: 0,
        child: Center(child: child),
      );
    }
    return Positioned(top: top, left: left, right: right, child: child);
  }

  Widget _box(double w, double h, {Color? color, BorderRadius? radius}) =>
      SizedBox(
        width: w,
        height: h,
        child: DecoratedBox(
          decoration: BoxDecoration(color: color, borderRadius: radius),
        ),
      );

  Widget _body({
    required double u,
    required Color body,
    required Color faceColor,
    required String topper,
    required String accessory,
    required String pattern,
    required double eyeW,
    required double eyeH,
    required double eyeScale,
    required double leafRad,
    required double bowPulse,
    required double lookX,
    required PetMood shown,
    required bool asleep,
  }) {
    BorderRadius r(double v) => BorderRadius.circular(v);
    final stroke2 = math.max(2.0, u * 0.045);
    final lens = u * 0.24;
    final lensBorder = math.max(1.5, u * 0.03);
    final gap = u * 0.2;
    final children = <Widget>[];

    if (topper == 'sprout') {
      // Its sprout: the one mark the creature shares with the brand. Pivots at its base.
      children.add(
        _at(
          -u * 0.2,
          Transform.rotate(
            angle: leafRad,
            alignment: Alignment.bottomCenter,
            child: SizedBox(
              width: u * 0.15,
              height: u * 0.26,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: _leaf,
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(u * 0.13),
                    topRight: Radius.circular(u * 0.13),
                    bottomLeft: Radius.circular(u * 0.13),
                    bottomRight: Radius.circular(u * 0.02),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
    }
    if (topper == 'antenna') {
      children.add(
        _at(
          -u * 0.2,
          Transform(
            alignment: Alignment.center,
            origin: Offset(0, u * 0.1),
            transform: Matrix4.rotationZ(leafRad),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                _box(u * 0.15, u * 0.15, color: _leaf, radius: r(u * 0.075)),
                _box(math.max(2, u * 0.035), u * 0.12, color: body),
              ],
            ),
          ),
        ),
      );
    }
    if (topper == 'ears') {
      for (final left in [true, false]) {
        children.add(
          _at(
            -u * 0.08,
            Transform.rotate(
              angle: leafRad,
              child: _box(u * 0.2, u * 0.22, color: body, radius: r(u * 0.1)),
            ),
            left: left ? u * 0.06 : null,
            right: left ? null : u * 0.06,
          ),
        );
      }
    }
    if (topper == 'bow') {
      children.add(
        _at(
          -u * 0.06,
          Transform.scale(
            scale: bowPulse,
            child: Transform.rotate(
              angle: 12 * math.pi / 180,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Transform.rotate(
                    angle: -22 * math.pi / 180,
                    child: _box(
                      u * 0.13,
                      u * 0.1,
                      color: _bow,
                      radius: r(u * 0.05),
                    ),
                  ),
                  _box(
                    u * 0.06,
                    u * 0.06,
                    color: _bowKnot,
                    radius: r(u * 0.03),
                  ),
                  Transform.rotate(
                    angle: 22 * math.pi / 180,
                    child: _box(
                      u * 0.13,
                      u * 0.1,
                      color: _bow,
                      radius: r(u * 0.05),
                    ),
                  ),
                ],
              ),
            ),
          ),
          right: u * 0.1,
        ),
      );
    }

    // The eyes (with glasses) and a poke of looking around.
    final eyesW = eyeW * 2 + gap;
    Widget eye() => Transform.scale(
      scaleY: eyeScale,
      child: _box(eyeW, eyeH, color: faceColor, radius: r(eyeW / 2)),
    );
    Widget ring(double left) => Positioned(
      left: left,
      top: -(lens - eyeH) / 2,
      child: Opacity(
        opacity: 0.95,
        child: Container(
          width: lens,
          height: lens,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: faceColor, width: lensBorder),
          ),
        ),
      ),
    );
    children.add(
      _at(
        u * 0.24,
        Transform.translate(
          offset: Offset(lookX, 0),
          child: SizedBox(
            width: eyesW,
            height: eyeH,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(left: 0, top: 0, child: eye()),
                Positioned(left: eyeW + gap, top: 0, child: eye()),
                if (accessory == 'glasses') ...[
                  ring(-(lens - eyeW) / 2),
                  ring(eyeW + gap - (lens - eyeW) / 2),
                  Positioned(
                    left: eyeW + (lens - eyeW) / 2 - u * 0.005,
                    top: eyeH / 2,
                    child: Opacity(
                      opacity: 0.95,
                      child: _box(
                        u * 0.2 - (lens - eyeW) + u * 0.01,
                        math.max(1.5, u * 0.03),
                        color: faceColor,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );

    if (pattern == 'spots') {
      children.addAll([
        _at(
          u * 0.08,
          _box(u * 0.1, u * 0.1, color: _spot, radius: r(u * 0.05)),
          left: u * 0.12,
        ),
        _at(
          u * 0.56,
          _box(u * 0.12, u * 0.12, color: _spot, radius: r(u * 0.06)),
          right: u * 0.12,
        ),
        _at(
          u * 0.12,
          _box(u * 0.07, u * 0.07, color: _spot, radius: r(u * 0.035)),
          right: u * 0.22,
        ),
      ]);
    }
    if (pattern == 'belly') {
      children.add(
        Positioned(
          bottom: u * 0.05,
          left: 0,
          right: 0,
          child: Center(
            child: _box(u * 0.46, u * 0.24, color: _spot, radius: r(u * 0.2)),
          ),
        ),
      );
    }
    if (accessory == 'headphones') {
      children.addAll([
        _at(
          -u * 0.03,
          CustomPaint(
            size: Size(u * 0.8, u * 0.42),
            painter: _ArchPainter(_headphone, stroke2),
          ),
        ),
        _at(
          u * 0.22,
          _box(u * 0.1, u * 0.22, color: _headphone, radius: r(u * 0.05)),
          left: -u * 0.03,
        ),
        _at(
          u * 0.22,
          _box(u * 0.1, u * 0.22, color: _headphone, radius: r(u * 0.05)),
          right: -u * 0.03,
        ),
      ]);
    }
    if (accessory == 'cap') {
      children.addAll([
        _at(
          -u * 0.12,
          _box(
            u * 0.56,
            u * 0.26,
            color: _cap,
            radius: BorderRadius.only(
              topLeft: Radius.circular(u * 0.28),
              topRight: Radius.circular(u * 0.28),
            ),
          ),
        ),
        _at(
          u * 0.1,
          _box(u * 0.24, u * 0.06, color: _cap, radius: r(u * 0.03)),
          right: u * 0.05,
        ),
        _at(
          -u * 0.15,
          _box(u * 0.07, u * 0.07, color: _capTop, radius: r(u * 0.035)),
        ),
      ]);
    }
    if (accessory == 'santa') {
      children.addAll([
        _at(
          -u * 0.2,
          Transform.rotate(
            angle: -8 * math.pi / 180,
            child: _box(
              u * 0.52,
              u * 0.32,
              color: _santa,
              radius: BorderRadius.only(
                topLeft: Radius.circular(u * 0.26),
                topRight: Radius.circular(u * 0.12),
                bottomRight: Radius.circular(u * 0.02),
              ),
            ),
          ),
          left: u * 0.1,
        ),
        _at(
          u * 0.06,
          _box(u * 0.66, u * 0.1, color: _santaTrim, radius: r(u * 0.05)),
        ),
        _at(
          -u * 0.22,
          _box(u * 0.12, u * 0.12, color: _santaTrim, radius: r(u * 0.06)),
          left: u * 0.06,
        ),
      ]);
    }
    if (accessory == 'witch') {
      children.addAll([
        _at(
          -u * 0.34,
          Transform.rotate(
            angle: 6 * math.pi / 180,
            child: CustomPaint(
              size: Size(u * 0.4, u * 0.4),
              painter: _TrianglePainter(_witch),
            ),
          ),
        ),
        _at(
          u * 0.04,
          _box(u * 0.72, u * 0.08, color: _witch, radius: r(u * 0.04)),
        ),
        _at(0, _box(u * 0.3, u * 0.05, color: _witchBand)),
      ]);
    }
    if (accessory == 'party') {
      children.addAll([
        _at(
          -u * 0.3,
          Transform.rotate(
            angle: -6 * math.pi / 180,
            child: CustomPaint(
              size: Size(u * 0.34, u * 0.36),
              painter: _TrianglePainter(_party),
            ),
          ),
        ),
        _at(
          -u * 0.34,
          _box(u * 0.1, u * 0.1, color: _partyPom, radius: r(u * 0.05)),
        ),
      ]);
    }
    if (accessory == 'scarf') {
      children.addAll([
        _at(
          u * 0.56,
          _box(u * 0.72, u * 0.12, color: _scarf, radius: r(u * 0.06)),
        ),
        _at(
          u * 0.62,
          _box(u * 0.1, u * 0.16, color: _scarfTail, radius: r(u * 0.04)),
          right: u * 0.16,
        ),
      ]);
    }

    Widget cheek() =>
        _box(u * 0.11, u * 0.07, color: _blush, radius: r(u * 0.05));
    children.addAll([
      _at(u * 0.42, cheek(), left: u * 0.1),
      _at(u * 0.42, cheek(), right: u * 0.1),
    ]);
    // The mouth: a smile, or a small "o" while it works.
    if (shown == PetMood.working) {
      children.add(
        _at(
          u * 0.5,
          Opacity(
            opacity: 0.9,
            child: _box(
              u * 0.08,
              u * 0.08,
              color: faceColor,
              radius: r(u * 0.04),
            ),
          ),
        ),
      );
    } else if (!asleep) {
      children.add(
        _at(
          u * 0.47,
          Opacity(
            opacity: 0.9,
            child: CustomPaint(
              size: Size(u * 0.15, u * 0.075),
              painter: _SmilePainter(faceColor, math.max(1.5, u * 0.03)),
            ),
          ),
        ),
      );
    }

    return Container(
      width: u * 0.84,
      height: u * 0.74,
      decoration: BoxDecoration(color: body, borderRadius: r(u * 0.42)),
      child: Stack(clipBehavior: Clip.none, children: children),
    );
  }
}

/// A "U": the left, right and bottom borders of a box with round bottom
/// corners, as the Expo client draws its smile.
class _SmilePainter extends CustomPainter {
  const _SmilePainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final outer = math.min(size.width / 2, size.height);
    final center = Offset(size.width / 2, size.height - outer);
    final radius = outer - width / 2;
    final path = Path()
      ..moveTo(center.dx - radius, 0)
      ..lineTo(center.dx - radius, center.dy)
      ..arcTo(
        Rect.fromCircle(center: center, radius: radius),
        math.pi,
        -math.pi,
        false,
      )
      ..lineTo(center.dx + radius, 0);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_SmilePainter o) => o.color != color || o.width != width;
}

/// The headphone band: the top, left and right borders of a box whose top
/// corners are as round as half its width.
class _ArchPainter extends CustomPainter {
  const _ArchPainter(this.color, this.width);
  final Color color;
  final double width;

  @override
  void paint(Canvas canvas, Size size) {
    final r = size.width / 2;
    final path = Path()
      ..moveTo(width / 2, size.height)
      ..lineTo(width / 2, r)
      ..arcTo(
        Rect.fromCircle(center: Offset(r, r), radius: r - width / 2),
        math.pi,
        math.pi,
        false,
      )
      ..lineTo(size.width - width / 2, size.height);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = width,
    );
  }

  @override
  bool shouldRepaint(_ArchPainter o) => o.color != color || o.width != width;
}

/// A cone: apex at the top middle, base along the bottom (the "zero width box
/// with a coloured bottom border" of the Expo client).
class _TrianglePainter extends CustomPainter {
  const _TrianglePainter(this.color);
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawPath(
      Path()
        ..moveTo(size.width / 2, 0)
        ..lineTo(size.width, size.height)
        ..lineTo(0, size.height)
        ..close(),
      Paint()..color = color,
    );
  }

  @override
  bool shouldRepaint(_TrianglePainter o) => o.color != color;
}
