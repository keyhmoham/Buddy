import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../design/theme/style_context.dart';
import 'tooti_bird.dart';

/// The parrot of the logo, alive: it blinks, looks where [look] says, opens its beak each time [says] changes and
/// lifts its wing in front of its eye while [hides]. It stands still for a person who asked for less movement.
class TootiParrot extends StatefulWidget {
  const TootiParrot({
    super.key,
    required this.size,
    this.look = Offset.zero,
    this.hides = false,
    this.says,
    this.flip = false,
    this.rings,
  });

  /// Of the disc behind it.
  final double size;

  /// Where it looks: -1 to 1, to its beak and down.
  final Offset look;
  final bool hides;
  final Object? says;
  final bool flip;
  final Color? rings;

  /// Whether it blinks by itself. Tests switch it off, or a clock would be left when they end.
  static bool blinks = true;

  @override
  State<TootiParrot> createState() => _TootiParrotState();
}

class _TootiParrotState extends State<TootiParrot> with TickerProviderStateMixin {
  late final _wing = AnimationController(vsync: this, value: widget.hides ? 1 : 0);
  late final _beak = AnimationController(vsync: this);
  late final _lid = AnimationController(vsync: this);
  late final _eye = AnimationController(vsync: this, value: 1);
  late final _all = Listenable.merge([_wing, _beak, _lid, _eye]);
  late Offset _from = widget.look;
  final _chance = math.Random();
  Timer? _next;

  @override
  void initState() {
    super.initState();
    if (TootiParrot.blinks) _waitToBlink();
  }

  void _waitToBlink() => _next = Timer(Duration(milliseconds: 2400 + _chance.nextInt(3200)), () {
    if (!mounted) return;
    if (!(MediaQuery.maybeDisableAnimationsOf(context) ?? false)) _once(_lid, 170);
    _waitToBlink();
  });

  void _once(AnimationController of, int milliseconds) => of
    ..duration = context.motion(milliseconds)
    ..forward(from: 0);

  Offset get _look => Offset.lerp(_from, widget.look, Curves.easeOut.transform(_eye.value))!;

  @override
  void didUpdateWidget(TootiParrot old) {
    super.didUpdateWidget(old);
    if (old.look != widget.look) {
      _from = Offset.lerp(_from, old.look, Curves.easeOut.transform(_eye.value))!;
      _once(_eye, 180);
    }
    if (old.hides != widget.hides) {
      _wing.animateTo(widget.hides ? 1 : 0, duration: context.motion(320), curve: Curves.easeInOutCubic);
    }
    if (old.says != widget.says) _once(_beak, 240);
  }

  @override
  void dispose() {
    _next?.cancel();
    for (final c in [_wing, _beak, _lid, _eye]) {
      c.dispose();
    }
    super.dispose();
  }

  /// There and back while [t] goes from 0 to 1.
  static double _swing(double t) => math.sin(math.pi * t).clamp(0, 1).toDouble();

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(
      child: AnimatedBuilder(
        animation: _all,
        builder: (context, _) => BirdOnDisc(
          size: widget.size,
          flip: widget.flip,
          rings: widget.rings,
          // Behind the wing the eye is shut too.
          pose: BirdPose(
            lid: math.max(_swing(_lid.value), _wing.value),
            beak: _swing(_beak.value),
            wing: _wing.value,
            look: _look,
          ),
        ),
      ),
    ),
  );
}
