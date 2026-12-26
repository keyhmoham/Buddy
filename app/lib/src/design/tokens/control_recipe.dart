import 'package:flutter/material.dart';
import '../customization/theme_pack.dart';

/// How corners are drawn for a control family.
enum ShapeKind {
  /// Continuous rounded rectangle (Material default).
  rounded,

  /// Fully pill / stadium.
  stadium,

  /// Near-squircle: large continuous radius relative to size.
  squircle,

  /// Hard corners (neo-brutal / dense modern).
  sharp,

  /// Cut / chamfered corners via BeveledRectangleBorder.
  cut,
}

/// How a control is filled.
enum FillKind {
  solid,
  tonal,
  outline,
  glass,
  gradient,
  text,
}

/// Ink / press feedback language.
enum InkKind {
  ripple,
  highlight,
  none,
}

/// Named accent role for fills, borders, and glows.
enum AccentRole {
  primary,
  secondary,
  surface,
  onSurface,
  success,
  warning,
  danger,
  custom,
}

/// Motion curve tokens packs can declare without shipping Dart.
enum MotionCurveKind {
  standard,
  emphasized,
  decelerate,
  accelerate,
  linear,
  spring,
}

/// Declarative gradient stop for pack fills / sheens.
@immutable
class GradientStopSpec {
  const GradientStopSpec({required this.color, this.stop});

  final Color color;
  final double? stop;

  Map<String, dynamic> toJson() => {
        'color': colorToHex(color),
        if (stop != null) 'stop': stop,
      };

  factory GradientStopSpec.fromJson(Map<String, dynamic> json) =>
      GradientStopSpec(
        color: parseColor(json['color']) ?? const Color(0xFF3B82F6),
        stop: json['stop'] == null ? null : parseDouble(json['stop'], 0),
      );
}

@immutable
class GradientSpec {
  const GradientSpec({
    this.stops = const [],
    this.beginX = -1,
    this.beginY = -1,
    this.endX = 1,
    this.endY = 1,
    this.radial = false,
  });

  final List<GradientStopSpec> stops;
  final double beginX;
  final double beginY;
  final double endX;
  final double endY;
  final bool radial;

  bool get isEmpty => stops.length < 2;

  Gradient? toGradient() {
    if (isEmpty) return null;
    final colors = [for (final s in stops) s.color];
    final hasStops = stops.every((s) => s.stop != null);
    final positions =
        hasStops ? [for (final s in stops) s.stop!.clamp(0.0, 1.0)] : null;
    if (radial) {
      return RadialGradient(
        colors: colors,
        stops: positions,
        center: Alignment(beginX, beginY),
        radius: 1.1,
      );
    }
    return LinearGradient(
      begin: Alignment(beginX, beginY),
      end: Alignment(endX, endY),
      colors: colors,
      stops: positions,
    );
  }

  Map<String, dynamic> toJson() => {
        'stops': stops.map((s) => s.toJson()).toList(),
        'begin': [beginX, beginY],
        'end': [endX, endY],
        if (radial) 'radial': true,
      };

  factory GradientSpec.fromJson(Map<String, dynamic> json) {
    final stops = <GradientStopSpec>[];
    final raw = json['stops'];
    if (raw is List) {
      for (final item in raw) {
        if (item is Map) {
          stops.add(
              GradientStopSpec.fromJson(Map<String, dynamic>.from(item)));
        }
      }
    }
    List<double> pair(Object? v, double a, double b) {
      if (v is List && v.length >= 2) {
        return [parseDouble(v[0], a), parseDouble(v[1], b)];
      }
      return [a, b];
    }

    final begin = pair(json['begin'], -1, -1);
    final end = pair(json['end'], 1, 1);
    return GradientSpec(
      stops: stops,
      beginX: begin[0],
      beginY: begin[1],
      endX: end[0],
      endY: end[1],
      radial: json['radial'] == true,
    );
  }
}

/// Graphical effects layered on a control (glow, blur, sheen, grain…).
@immutable
class ControlEffects {
  const ControlEffects({
    this.opacity = 1,
    this.blur = 0,
    this.glow = 0,
    this.glowSpread = 0,
    this.sheen = 0,
    this.grain = 0,
    this.saturate = 1,
    this.contrast = 1,
    this.parallax = 0,
    this.focusRing = 0,
    this.focusRingAlpha = 0.35,
    this.backdropBlur = 0,
  });

  final double opacity;
  final double blur;
  final double glow;
  final double glowSpread;
  final double sheen;
  final double grain;
  final double saturate;
  final double contrast;
  final double parallax;
  final double focusRing;
  final double focusRingAlpha;
  final double backdropBlur;

  bool get isIdentity =>
      opacity == 1 &&
      blur <= 0 &&
      glow <= 0 &&
      sheen <= 0 &&
      grain <= 0 &&
      saturate == 1 &&
      contrast == 1 &&
      parallax <= 0 &&
      focusRing <= 0 &&
      backdropBlur <= 0;

  ControlEffects copyWith({
    double? opacity,
    double? blur,
    double? glow,
    double? glowSpread,
    double? sheen,
    double? grain,
    double? saturate,
    double? contrast,
    double? parallax,
    double? focusRing,
    double? focusRingAlpha,
    double? backdropBlur,
  }) =>
      ControlEffects(
        opacity: opacity ?? this.opacity,
        blur: blur ?? this.blur,
        glow: glow ?? this.glow,
        glowSpread: glowSpread ?? this.glowSpread,
        sheen: sheen ?? this.sheen,
        grain: grain ?? this.grain,
        saturate: saturate ?? this.saturate,
        contrast: contrast ?? this.contrast,
        parallax: parallax ?? this.parallax,
        focusRing: focusRing ?? this.focusRing,
        focusRingAlpha: focusRingAlpha ?? this.focusRingAlpha,
        backdropBlur: backdropBlur ?? this.backdropBlur,
      );

  ControlEffects merge(ControlEffects? other) {
    if (other == null) return this;
    return copyWith(
      opacity: other.opacity != 1 ? other.opacity : opacity,
      blur: other.blur > 0 ? other.blur : blur,
      glow: other.glow > 0 ? other.glow : glow,
      glowSpread: other.glowSpread > 0 ? other.glowSpread : glowSpread,
      sheen: other.sheen > 0 ? other.sheen : sheen,
      grain: other.grain > 0 ? other.grain : grain,
      saturate: other.saturate != 1 ? other.saturate : saturate,
      contrast: other.contrast != 1 ? other.contrast : contrast,
      parallax: other.parallax > 0 ? other.parallax : parallax,
      focusRing: other.focusRing > 0 ? other.focusRing : focusRing,
      focusRingAlpha:
          other.focusRing > 0 ? other.focusRingAlpha : focusRingAlpha,
      backdropBlur: other.backdropBlur > 0 ? other.backdropBlur : backdropBlur,
    );
  }

  Map<String, dynamic> toJson() => {
        if (opacity != 1) 'opacity': opacity,
        if (blur > 0) 'blur': blur,
        if (glow > 0) 'glow': glow,
        if (glowSpread > 0) 'glow_spread': glowSpread,
        if (sheen > 0) 'sheen': sheen,
        if (grain > 0) 'grain': grain,
        if (saturate != 1) 'saturate': saturate,
        if (contrast != 1) 'contrast': contrast,
        if (parallax > 0) 'parallax': parallax,
        if (focusRing > 0) 'focus_ring': focusRing,
        if (focusRingAlpha != 0.35) 'focus_ring_alpha': focusRingAlpha,
        if (backdropBlur > 0) 'backdrop_blur': backdropBlur,
      };

  factory ControlEffects.fromJson(Map<String, dynamic> json) => ControlEffects(
        opacity: parseDouble(json['opacity'], 1),
        blur: parseDouble(json['blur'], 0),
        glow: parseDouble(json['glow'], 0),
        glowSpread: parseDouble(json['glow_spread'], 0),
        sheen: parseDouble(json['sheen'], 0),
        grain: parseDouble(json['grain'], 0),
        saturate: parseDouble(json['saturate'], 1),
        contrast: parseDouble(json['contrast'], 1),
        parallax: parseDouble(json['parallax'], 0),
        focusRing: parseDouble(json['focus_ring'], 0),
        focusRingAlpha: parseDouble(json['focus_ring_alpha'], 0.35),
        backdropBlur: parseDouble(json['backdrop_blur'], 0),
      );
}

/// Per-control motion (press scale, hover lift, durations, curves).
@immutable
class ControlMotion {
  const ControlMotion({
    this.durationMs = 180,
    this.curve = MotionCurveKind.standard,
    this.pressScale = 1,
    this.hoverLift = 0,
    this.hoverScale = 1,
    this.enterOffsetY = 0,
    this.reduceMotion = false,
  });

  final int durationMs;
  final MotionCurveKind curve;
  final double pressScale;
  final double hoverLift;
  final double hoverScale;
  final double enterOffsetY;
  final bool reduceMotion;

  bool get isIdentity =>
      durationMs == 180 &&
      curve == MotionCurveKind.standard &&
      pressScale == 1 &&
      hoverLift == 0 &&
      hoverScale == 1 &&
      enterOffsetY == 0 &&
      !reduceMotion;

  Curve get flutterCurve => switch (curve) {
        MotionCurveKind.emphasized => Curves.easeInOutCubicEmphasized,
        MotionCurveKind.decelerate => Curves.easeOutCubic,
        MotionCurveKind.accelerate => Curves.easeInCubic,
        MotionCurveKind.linear => Curves.linear,
        MotionCurveKind.spring => Curves.elasticOut,
        MotionCurveKind.standard => Curves.easeOutCubic,
      };

  Duration get duration => Duration(milliseconds: durationMs.clamp(0, 2000));

  ControlMotion copyWith({
    int? durationMs,
    MotionCurveKind? curve,
    double? pressScale,
    double? hoverLift,
    double? hoverScale,
    double? enterOffsetY,
    bool? reduceMotion,
  }) =>
      ControlMotion(
        durationMs: durationMs ?? this.durationMs,
        curve: curve ?? this.curve,
        pressScale: pressScale ?? this.pressScale,
        hoverLift: hoverLift ?? this.hoverLift,
        hoverScale: hoverScale ?? this.hoverScale,
        enterOffsetY: enterOffsetY ?? this.enterOffsetY,
        reduceMotion: reduceMotion ?? this.reduceMotion,
      );

  ControlMotion merge(ControlMotion? other) {
    if (other == null) return this;
    return copyWith(
      durationMs: other.durationMs != 180 ? other.durationMs : durationMs,
      curve: other.curve != MotionCurveKind.standard ? other.curve : curve,
      pressScale: other.pressScale != 1 ? other.pressScale : pressScale,
      hoverLift: other.hoverLift != 0 ? other.hoverLift : hoverLift,
      hoverScale: other.hoverScale != 1 ? other.hoverScale : hoverScale,
      enterOffsetY: other.enterOffsetY != 0 ? other.enterOffsetY : enterOffsetY,
      reduceMotion: other.reduceMotion || reduceMotion,
    );
  }

  Map<String, dynamic> toJson() => {
        if (durationMs != 180) 'duration_ms': durationMs,
        if (curve != MotionCurveKind.standard) 'curve': curve.name,
        if (pressScale != 1) 'press_scale': pressScale,
        if (hoverLift != 0) 'hover_lift': hoverLift,
        if (hoverScale != 1) 'hover_scale': hoverScale,
        if (enterOffsetY != 0) 'enter_offset_y': enterOffsetY,
        if (reduceMotion) 'reduce_motion': true,
      };

  factory ControlMotion.fromJson(Map<String, dynamic> json) => ControlMotion(
        durationMs: parseInt(json['duration_ms'], 180),
        curve: curveOf(json['curve']),
        pressScale: parseDouble(json['press_scale'], 1),
        hoverLift: parseDouble(json['hover_lift'], 0),
        hoverScale: parseDouble(json['hover_scale'], 1),
        enterOffsetY: parseDouble(json['enter_offset_y'], 0),
        reduceMotion: json['reduce_motion'] == true,
      );

  static MotionCurveKind curveOf(Object? raw) {
    final s = '$raw';
    for (final v in MotionCurveKind.values) {
      if (v.name == s) return v;
    }
    return MotionCurveKind.standard;
  }
}

@immutable
class ControlTypography {
  const ControlTypography({
    this.size,
    this.weight,
    this.letterSpacing,
    this.height,
    this.allCaps = false,
    this.fontFamily = '',
  });

  final double? size;
  final int? weight;
  final double? letterSpacing;
  final double? height;
  final bool allCaps;
  final String fontFamily;

  bool get isEmpty =>
      size == null &&
      weight == null &&
      letterSpacing == null &&
      height == null &&
      !allCaps &&
      fontFamily.isEmpty;

  TextStyle apply(TextStyle base) {
    FontWeight? w;
    if (weight != null) {
      w = FontWeight.values.firstWhere(
        (x) => x.value == weight,
        orElse: () => FontWeight.w700,
      );
    }
    return base.copyWith(
      fontSize: size,
      fontWeight: w,
      letterSpacing: letterSpacing,
      height: height,
      fontFamily: fontFamily.isEmpty ? null : fontFamily,
    );
  }

  Map<String, dynamic> toJson() => {
        if (size != null) 'size': size,
        if (weight != null) 'weight': weight,
        if (letterSpacing != null) 'letter_spacing': letterSpacing,
        if (height != null) 'height': height,
        if (allCaps) 'all_caps': true,
        if (fontFamily.isNotEmpty) 'font_family': fontFamily,
      };

  factory ControlTypography.fromJson(Map<String, dynamic> json) =>
      ControlTypography(
        size: json['size'] == null ? null : parseDouble(json['size'], 14),
        weight: json['weight'] == null ? null : parseInt(json['weight'], 700),
        letterSpacing: json['letter_spacing'] == null
            ? null
            : parseDouble(json['letter_spacing'], 0),
        height: json['height'] == null ? null : parseDouble(json['height'], 1),
        allCaps: json['all_caps'] == true,
        fontFamily: '${json['font_family'] ?? ''}',
      );
}

@immutable
class ControlIconography {
  const ControlIconography({
    this.size,
    this.filled = false,
    this.weight,
    this.opticalSize,
  });

  final double? size;
  final bool filled;
  final double? weight;
  final double? opticalSize;

  bool get isEmpty =>
      size == null && !filled && weight == null && opticalSize == null;

  Map<String, dynamic> toJson() => {
        if (size != null) 'size': size,
        if (filled) 'filled': true,
        if (weight != null) 'weight': weight,
        if (opticalSize != null) 'optical_size': opticalSize,
      };

  factory ControlIconography.fromJson(Map<String, dynamic> json) =>
      ControlIconography(
        size: json['size'] == null ? null : parseDouble(json['size'], 22),
        filled: json['filled'] == true,
        weight: json['weight'] == null ? null : parseDouble(json['weight'], 400),
        opticalSize: json['optical_size'] == null
            ? null
            : parseDouble(json['optical_size'], 24),
      );
}

/// State deltas layered onto a base [ControlRecipe].
@immutable
class ControlStateStyle {
  const ControlStateStyle({
    this.fill,
    this.borderWidth,
    this.borderAlpha,
    this.elevation,
    this.opacity,
    this.scale,
    this.glow,
    this.accentRole,
  });

  final FillKind? fill;
  final double? borderWidth;
  final double? borderAlpha;
  final double? elevation;
  final double? opacity;
  final double? scale;
  final double? glow;
  final AccentRole? accentRole;

  bool get isEmpty =>
      fill == null &&
      borderWidth == null &&
      borderAlpha == null &&
      elevation == null &&
      opacity == null &&
      scale == null &&
      glow == null &&
      accentRole == null;

  Map<String, dynamic> toJson() => {
        if (fill != null) 'fill': fill!.name,
        if (borderWidth != null) 'border_width': borderWidth,
        if (borderAlpha != null) 'border_alpha': borderAlpha,
        if (elevation != null) 'elevation': elevation,
        if (opacity != null) 'opacity': opacity,
        if (scale != null) 'scale': scale,
        if (glow != null) 'glow': glow,
        if (accentRole != null) 'accent': accentRole!.name,
      };

  factory ControlStateStyle.fromJson(Map<String, dynamic> json) =>
      ControlStateStyle(
        fill: json['fill'] == null
            ? null
            : ControlRecipe._fill(json['fill'], FillKind.solid),
        borderWidth: json['border_width'] == null
            ? null
            : parseDouble(json['border_width'], 0),
        borderAlpha: json['border_alpha'] == null
            ? null
            : parseDouble(json['border_alpha'], 0),
        elevation: json['elevation'] == null
            ? null
            : parseDouble(json['elevation'], 0),
        opacity:
            json['opacity'] == null ? null : parseDouble(json['opacity'], 1),
        scale: json['scale'] == null ? null : parseDouble(json['scale'], 1),
        glow: json['glow'] == null ? null : parseDouble(json['glow'], 0),
        accentRole: _accent(json['accent']),
      );

  static AccentRole? _accent(Object? raw) {
    if (raw == null) return null;
    final s = '$raw';
    for (final v in AccentRole.values) {
      if (v.name == s) return v;
    }
    return null;
  }
}

@immutable
class ControlStates {
  const ControlStates({
    this.hovered = const ControlStateStyle(),
    this.pressed = const ControlStateStyle(),
    this.focused = const ControlStateStyle(),
    this.selected = const ControlStateStyle(),
    this.disabled = const ControlStateStyle(),
  });

  final ControlStateStyle hovered;
  final ControlStateStyle pressed;
  final ControlStateStyle focused;
  final ControlStateStyle selected;
  final ControlStateStyle disabled;

  bool get isEmpty =>
      hovered.isEmpty &&
      pressed.isEmpty &&
      focused.isEmpty &&
      selected.isEmpty &&
      disabled.isEmpty;

  ControlStateStyle forFlags({
    bool hovered = false,
    bool pressed = false,
    bool focused = false,
    bool selected = false,
    bool disabled = false,
  }) {
    if (disabled) return this.disabled;
    if (pressed) return this.pressed;
    if (selected) return this.selected;
    if (focused) return this.focused;
    if (hovered) return this.hovered;
    return const ControlStateStyle();
  }

  Map<String, dynamic> toJson() => {
        if (!hovered.isEmpty) 'hovered': hovered.toJson(),
        if (!pressed.isEmpty) 'pressed': pressed.toJson(),
        if (!focused.isEmpty) 'focused': focused.toJson(),
        if (!selected.isEmpty) 'selected': selected.toJson(),
        if (!disabled.isEmpty) 'disabled': disabled.toJson(),
      };

  factory ControlStates.fromJson(Map<String, dynamic> json) {
    ControlStateStyle read(String key) => json[key] is Map
        ? ControlStateStyle.fromJson(Map<String, dynamic>.from(json[key] as Map))
        : const ControlStateStyle();
    return ControlStates(
      hovered: read('hovered'),
      pressed: read('pressed'),
      focused: read('focused'),
      selected: read('selected'),
      disabled: read('disabled'),
    );
  }
}

@immutable
class ControlRecipe {
  const ControlRecipe({
    this.shape = ShapeKind.rounded,
    this.fill = FillKind.solid,
    this.radius = 16,
    this.borderWidth = 0,
    this.borderAlpha = 0.4,
    this.elevation = 0,
    this.paddingH = 12,
    this.paddingV = 10,
    this.ink = InkKind.ripple,
    this.minHeight,
    this.maxWidth,
    this.accentRole = AccentRole.primary,
    this.gradient,
    this.effects = const ControlEffects(),
    this.motion = const ControlMotion(),
    this.typography = const ControlTypography(),
    this.iconography = const ControlIconography(),
    this.states = const ControlStates(),
    this.clip = true,
    this.labelsUppercase = false,
  });

  final ShapeKind shape;
  final FillKind fill;
  final double radius;
  final double borderWidth;
  final double borderAlpha;
  final double elevation;
  final double paddingH;
  final double paddingV;
  final InkKind ink;
  final double? minHeight;
  final double? maxWidth;
  final AccentRole accentRole;
  final GradientSpec? gradient;
  final ControlEffects effects;
  final ControlMotion motion;
  final ControlTypography typography;
  final ControlIconography iconography;
  final ControlStates states;
  final bool clip;
  final bool labelsUppercase;

  ControlRecipe copyWith({
    ShapeKind? shape,
    FillKind? fill,
    double? radius,
    double? borderWidth,
    double? borderAlpha,
    double? elevation,
    double? paddingH,
    double? paddingV,
    InkKind? ink,
    double? minHeight,
    double? maxWidth,
    AccentRole? accentRole,
    GradientSpec? gradient,
    ControlEffects? effects,
    ControlMotion? motion,
    ControlTypography? typography,
    ControlIconography? iconography,
    ControlStates? states,
    bool? clip,
    bool? labelsUppercase,
  }) =>
      ControlRecipe(
        shape: shape ?? this.shape,
        fill: fill ?? this.fill,
        radius: radius ?? this.radius,
        borderWidth: borderWidth ?? this.borderWidth,
        borderAlpha: borderAlpha ?? this.borderAlpha,
        elevation: elevation ?? this.elevation,
        paddingH: paddingH ?? this.paddingH,
        paddingV: paddingV ?? this.paddingV,
        ink: ink ?? this.ink,
        minHeight: minHeight ?? this.minHeight,
        maxWidth: maxWidth ?? this.maxWidth,
        accentRole: accentRole ?? this.accentRole,
        gradient: gradient ?? this.gradient,
        effects: effects ?? this.effects,
        motion: motion ?? this.motion,
        typography: typography ?? this.typography,
        iconography: iconography ?? this.iconography,
        states: states ?? this.states,
        clip: clip ?? this.clip,
        labelsUppercase: labelsUppercase ?? this.labelsUppercase,
      );

  ControlRecipe mergeStyle(ComponentStyle style) => copyWith(
        shape: style.shapeKind ?? shape,
        fill: style.fillKind ?? fill,
        radius: style.radius ?? radius,
        borderWidth: style.borderWidth ?? borderWidth,
        borderAlpha: style.borderAlpha ?? borderAlpha,
        elevation: style.elevation ?? elevation,
        paddingH: style.padding ?? paddingH,
        paddingV: style.paddingV ?? paddingV,
        ink: style.inkKind ?? ink,
        minHeight: style.minHeight ?? minHeight,
        accentRole: style.accentRole ?? accentRole,
        effects: style.effects != null ? effects.merge(style.effects) : effects,
        motion: style.motion != null ? motion.merge(style.motion) : motion,
        typography: style.typography ?? typography,
        iconography: style.iconography ?? iconography,
        states: style.states ?? states,
        gradient: style.gradient ?? gradient,
      );

  /// Applies a state delta (hover/press/…) onto this recipe.
  ControlRecipe withState(ControlStateStyle state) {
    if (state.isEmpty) return this;
    return copyWith(
      fill: state.fill ?? fill,
      borderWidth: state.borderWidth ?? borderWidth,
      borderAlpha: state.borderAlpha ?? borderAlpha,
      elevation: state.elevation ?? elevation,
      accentRole: state.accentRole ?? accentRole,
      effects: effects.copyWith(
        opacity: state.opacity ?? effects.opacity,
        glow: state.glow ?? effects.glow,
      ),
      motion: motion.copyWith(
        pressScale: state.scale ?? motion.pressScale,
      ),
    );
  }

  OutlinedBorder border({Color? sideColor}) {
    final side = borderWidth > 0 && sideColor != null
        ? BorderSide(
            color: sideColor.withValues(alpha: borderAlpha), width: borderWidth)
        : BorderSide.none;
    return switch (shape) {
      ShapeKind.stadium => StadiumBorder(side: side),
      ShapeKind.sharp => RoundedRectangleBorder(
          borderRadius: BorderRadius.zero,
          side: side,
        ),
      ShapeKind.cut => BeveledRectangleBorder(
          borderRadius: BorderRadius.circular(radius.clamp(0, 16)),
          side: side,
        ),
      ShapeKind.squircle => RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius <= 0 ? 28 : radius * 1.35),
          side: side,
        ),
      ShapeKind.rounded => RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(radius),
          side: side,
        ),
    };
  }

  BorderRadius get borderRadius => switch (shape) {
        ShapeKind.stadium => BorderRadius.circular(999),
        ShapeKind.sharp => BorderRadius.zero,
        ShapeKind.squircle =>
          BorderRadius.circular(radius <= 0 ? 28 : radius * 1.35),
        ShapeKind.cut || ShapeKind.rounded => BorderRadius.circular(radius),
      };

  Map<String, dynamic> toJson() => {
        'shape': shape.name,
        'fill': fill.name,
        'radius': radius,
        if (borderWidth != 0) 'border_width': borderWidth,
        if (borderAlpha != 0.4) 'border_alpha': borderAlpha,
        if (elevation != 0) 'elevation': elevation,
        'padding_h': paddingH,
        'padding_v': paddingV,
        'ink': ink.name,
        if (minHeight != null) 'min_height': minHeight,
        if (maxWidth != null) 'max_width': maxWidth,
        if (accentRole != AccentRole.primary) 'accent': accentRole.name,
        if (gradient != null && !gradient!.isEmpty) 'gradient': gradient!.toJson(),
        if (!effects.isIdentity) 'effects': effects.toJson(),
        if (!motion.isIdentity) 'motion': motion.toJson(),
        if (!typography.isEmpty) 'typography': typography.toJson(),
        if (!iconography.isEmpty) 'iconography': iconography.toJson(),
        if (!states.isEmpty) 'states': states.toJson(),
        if (!clip) 'clip': false,
        if (labelsUppercase) 'labels_uppercase': true,
      };

  factory ControlRecipe.fromJson(
    Map<String, dynamic> json, [
    ControlRecipe fallback = const ControlRecipe(),
  ]) =>
      ControlRecipe(
        shape: _shape(json['shape'], fallback.shape),
        fill: _fill(json['fill'], fallback.fill),
        radius: parseDouble(json['radius'], fallback.radius),
        borderWidth: parseDouble(json['border_width'], fallback.borderWidth),
        borderAlpha: parseDouble(json['border_alpha'], fallback.borderAlpha),
        elevation: parseDouble(json['elevation'], fallback.elevation),
        paddingH: parseDouble(json['padding_h'], fallback.paddingH),
        paddingV: parseDouble(json['padding_v'], fallback.paddingV),
        ink: inkOf(json['ink'], fallback.ink),
        minHeight: json['min_height'] == null
            ? fallback.minHeight
            : parseDouble(json['min_height'], 0),
        maxWidth: json['max_width'] == null
            ? fallback.maxWidth
            : parseDouble(json['max_width'], 0),
        accentRole: _accentRole(json['accent'], fallback.accentRole),
        gradient: json['gradient'] is Map
            ? GradientSpec.fromJson(
                Map<String, dynamic>.from(json['gradient'] as Map))
            : fallback.gradient,
        effects: json['effects'] is Map
            ? ControlEffects.fromJson(
                Map<String, dynamic>.from(json['effects'] as Map))
            : fallback.effects,
        motion: json['motion'] is Map
            ? ControlMotion.fromJson(
                Map<String, dynamic>.from(json['motion'] as Map))
            : fallback.motion,
        typography: json['typography'] is Map
            ? ControlTypography.fromJson(
                Map<String, dynamic>.from(json['typography'] as Map))
            : fallback.typography,
        iconography: json['iconography'] is Map
            ? ControlIconography.fromJson(
                Map<String, dynamic>.from(json['iconography'] as Map))
            : fallback.iconography,
        states: json['states'] is Map
            ? ControlStates.fromJson(
                Map<String, dynamic>.from(json['states'] as Map))
            : fallback.states,
        clip: json['clip'] is bool ? json['clip'] as bool : fallback.clip,
        labelsUppercase: json['labels_uppercase'] == true ||
            fallback.labelsUppercase,
      );

  static ShapeKind _shape(Object? raw, ShapeKind fallback) {
    final s = '$raw';
    for (final v in ShapeKind.values) {
      if (v.name == s) return v;
    }
    return fallback;
  }

  static FillKind _fill(Object? raw, FillKind fallback) {
    final s = '$raw';
    for (final v in FillKind.values) {
      if (v.name == s) return v;
    }
    return fallback;
  }

  static InkKind inkOf(Object? raw, InkKind fallback) {
    final s = '$raw';
    for (final v in InkKind.values) {
      if (v.name == s) return v;
    }
    return fallback;
  }

  static AccentRole _accentRole(Object? raw, AccentRole fallback) {
    if (raw == null) return fallback;
    final s = '$raw';
    for (final v in AccentRole.values) {
      if (v.name == s) return v;
    }
    return fallback;
  }
}
