import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../customization/props/props.dart';
import '../tokens/app_icons.dart';
import 'shapes.dart';
import 'style_context.dart';

/// The switch of the app, in the corners of the theme's buttons.
class PackSwitch extends StatelessWidget {
  const PackSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.showIcons = false,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;

  /// A tick or a cross on the knob.
  final bool showIcons;

  static const _height = 28.0;
  static const _inset = 3.0;

  @override
  Widget build(BuildContext context) {
    final style = context.style, p = style.palette;
    final on = onChanged != null;
    final line = style.line(ShapeProps.buttonLine);
    final radius = style(ShapeProps.button);
    final knob = _height - 2 * (_inset + math.max(0, line.width - 1));
    final fill = value ? p.accent : p.switchOff;
    return Semantics(
      toggled: value,
      enabled: on,
      onTap: on ? () => onChanged!(!value) : null,
      child: MouseRegion(
        cursor: on ? SystemMouseCursors.click : MouseCursor.defer,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: on ? () => onChanged!(!value) : null,
          child: Opacity(
            opacity: on ? 1 : .5,
            // Drawn lower than it is to the finger.
            child: SizedBox(
              width: 48,
              height: 44,
              child: Center(
                child: AnimatedContainer(
                  duration: context.motion(160),
                  curve: context.motionCurve,
                  height: _height,
                  padding: EdgeInsets.all((_height - knob) / 2),
                  alignment: value
                      ? AlignmentDirectional.centerEnd
                      : AlignmentDirectional.centerStart,
                  decoration: ShapeDecoration(
                    color: fill,
                    shape: style.shape(
                      math.min(radius, _height / 2),
                      side: line,
                    ),
                  ),
                  child: SizedBox.square(
                    dimension: knob,
                    child: DecoratedBox(
                      decoration: ShapeDecoration(
                        color: Colors.white,
                        shape: style.shape(
                          math.max(0, math.min(radius, _height / 2) - _inset),
                        ),
                      ),
                      child: showIcons
                          ? Icon(
                              value ? AppIcons.check : AppIcons.close,
                              size: knob * .65,
                              color: value ? p.accentText : p.secondary,
                            )
                          : null,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
