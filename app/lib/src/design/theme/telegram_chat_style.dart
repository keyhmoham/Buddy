import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../tokens/app_text.dart';
import '../tokens/buddy_tokens.dart';
import '../tokens/design_palette.dart';

/// Chat message look of Telegram for Android: bubble outline, tail and sizes; colours come from the app theme.
///
/// The numbers come from the Telegram Android sources (ChatMessageCell, MessageDrawable.generatePath,
/// Theme). The service-pill colour is computed from the wallpaper in Telegram; here it is a translucent scrim.
class TelegramChat {
  const TelegramChat._({
    required this.dark,
    required this.bubbleIn,
    required this.bubbleOut,
    required this.textIn,
    required this.textOut,
    required this.timeIn,
    required this.timeOut,
    required this.linkIn,
    required this.linkOut,
    required this.checkOut,
    required this.nameIn,
    required this.nameOut,
    required this.lineIn,
    required this.lineOut,
    required this.seekIn,
    required this.seekOut,
    required this.fillIn,
    required this.fillOut,
    required this.fileIn,
    required this.fileOut,
    required this.service,
  });

  final bool dark;
  final Color bubbleIn, bubbleOut;
  final Color textIn, textOut;
  final Color timeIn, timeOut;
  final Color linkIn, linkOut;
  final Color checkOut;
  final Color nameIn, nameOut; // reply name / site name
  final Color lineIn, lineOut; // reply bar
  final Color seekIn, seekOut; // voice track, unplayed
  final Color fillIn, fillOut; // voice track, played; play button
  final Color fileIn, fileOut;
  final Color service;

  /// Telegram's roles filled from the app's own colours, so a bubble follows the theme pack and light/dark:
  /// yours in the primary container, theirs one step above the surface, ink and accents from the scheme.
  factory TelegramChat.fromScheme(ColorScheme s) {
    final outInk = s.onPrimaryContainer;
    final inInk = s.onSurface;
    return TelegramChat._(
      dark: s.brightness == Brightness.dark,
      bubbleIn: s.surfaceContainerHigh,
      bubbleOut: s.primaryContainer,
      textIn: inInk,
      textOut: outInk,
      timeIn: inInk.withValues(alpha: .5),
      timeOut: outInk.withValues(alpha: .6),
      linkIn: s.primary,
      linkOut: outInk,
      checkOut: s.primary,
      nameIn: s.primary,
      nameOut: outInk,
      lineIn: s.primary,
      lineOut: outInk,
      seekIn: s.primary.withValues(alpha: .25),
      seekOut: outInk.withValues(alpha: .25),
      fillIn: s.primary,
      fillOut: s.primary,
      fileIn: s.surfaceContainerHighest,
      fileOut: outInk.withValues(alpha: .1),
      service: s.scrim.withValues(alpha: .45),
    );
  }

  static TelegramChat of(BuildContext context) {
    final base = TelegramChat.fromScheme(Theme.of(context).colorScheme);
    if (!(BuddyTokens.maybeOf(context)?.flatCards ?? false)) return base;
    final p = context.palette;
    return base._flat(p);
  }

  /// The design's bubbles: a quiet accent with plain ink for yours, a card for theirs.
  TelegramChat _flat(DesignPalette p) => TelegramChat._(
    dark: dark,
    bubbleIn: p.bubbleIn,
    bubbleOut: p.bubbleOut,
    textIn: p.ink,
    textOut: p.ink,
    timeIn: p.muted,
    timeOut: p.secondary,
    linkIn: p.accentText,
    linkOut: p.onSoft,
    checkOut: p.accentText,
    nameIn: p.accentText,
    nameOut: p.onSoft,
    lineIn: p.accent,
    lineOut: p.onSoft,
    seekIn: p.accent.withValues(alpha: .25),
    seekOut: p.onSoft.withValues(alpha: .25),
    fillIn: p.accentText,
    fillOut: p.accentText,
    fileIn: p.ask,
    fileOut: p.onSoft.withValues(alpha: .1),
    service: service,
  );

  Color bubble(bool mine) => mine ? bubbleOut : bubbleIn;
  Color text(bool mine) => mine ? textOut : textIn;
  Color time(bool mine) => mine ? timeOut : timeIn;
  Color link(bool mine) => mine ? linkOut : linkIn;
  Color name(bool mine) => mine ? nameOut : nameIn;
  Color line(bool mine) => mine ? lineOut : lineIn;
  Color seek(bool mine) => mine ? seekOut : seekIn;
  Color fill(bool mine) => mine ? fillOut : fillIn;
  Color file(bool mine) => mine ? fileOut : fileIn;

  /// The colour of the name above a message.
  Color sender(BuildContext context, String key) =>
      context.flatDesign ? nameIn : senderColor(key, dark: dark);

  /// The colour of a stranger's name above their message, one of seven by who they are.
  static Color senderColor(String key, {bool dark = false}) {
    var h = 0;
    for (final c in key.codeUnits) {
      h = (h * 31 + c) & 0x7fffffff;
    }
    final palette = dark ? _senderDark : _senderLight;
    return palette[h % palette.length];
  }

  static const _senderLight = [
    Color(0xFFCC5049),
    Color(0xFFD67722),
    Color(0xFF955CDB),
    Color(0xFF40A920),
    Color(0xFF309EBA),
    Color(0xFF368AD1),
    Color(0xFFC7508B),
  ];
  static const _senderDark = [
    Color(0xFFFF8E86),
    Color(0xFFFFA357),
    Color(0xFFB18FFF),
    Color(0xFF7BD25B),
    Color(0xFF59C6DF),
    Color(0xFF6CB6FF),
    Color(0xFFF08BB5),
  ];

  // Sizes in dp / sp, as in ChatMessageCell.
  static const double radius = 18; // bubble corner
  static const double near = 6; // corner on the side a run of messages is joined on
  static const double mediaRadius = 15; // a photo with no bubble round it
  static const double textSize = 15;
  static const double nameSize = 13;
  static const double timeSize = 12;
  static const double serviceSize = 12;
  static const double voiceButton = 44;

  /// Space the text keeps from the bubble's edges. The tail's side is wider in Telegram only by the tail itself,
  /// which here is drawn outside the box.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(12, 8, 12, 7);

  /// The widest a bubble gets on a screen [width] dp wide.
  static double maxBubble(double width, {bool flat = false}) => flat
      ? (width * 290 / 390).clamp(240.0, 480.0)
      : (width - 80).clamp(240.0, 480.0);
}

/// A chat bubble outline: round corners, the corner on the sender's side tight where the message
/// joins its neighbours, and a tail at the bottom corner of the last message of a run.
///
/// [tailAtRight] says which side the sender is on; [joinedAbove] / [joinedBelow] say the neighbour is by
/// the same sender. A bubble with [joinedBelow] has no tail.
class TelegramBubbleBorder extends ShapeBorder {
  const TelegramBubbleBorder({
    required this.tailAtRight,
    this.joinedAbove = false,
    this.joinedBelow = false,
    this.tight = false,
  });

  /// No tail and no joined corners: every bubble has one tight corner, at the
  /// top on the sender's side.
  final bool tight;
  final bool tailAtRight;
  final bool joinedAbove;
  final bool joinedBelow;

  bool get hasTail => !joinedBelow;

  @override
  EdgeInsetsGeometry get dimensions => EdgeInsets.zero;

  @override
  ShapeBorder scale(double t) => this;

  @override
  Path getInnerPath(Rect rect, {TextDirection? textDirection}) => getOuterPath(rect, textDirection: textDirection);

  @override
  void paint(Canvas canvas, Rect rect, {TextDirection? textDirection}) {}

  @override
  Path getOuterPath(Rect rect, {TextDirection? textDirection}) {
    const r = TelegramChat.radius;
    const n = TelegramChat.near;
    final h = rect.height;
    double cap(double v) => math.min(v, h / 2);
    // Corners, clockwise from the top left, when the tail is on the right; mirrored below for the left.
    final topNear = cap(joinedAbove || tight ? n : r);
    final botNear = cap(joinedBelow && !tight ? n : r);
    final rr = cap(r);
    final hasTail = this.hasTail && !tight;
    final path = Path();
    final l = rect.left, rt = rect.right, t = rect.top, b = rect.bottom;
    if (tailAtRight) {
      path.moveTo(l + rr, t);
      path.lineTo(rt - topNear, t);
      path.arcToPoint(Offset(rt, t + topNear), radius: Radius.circular(topNear));
      if (hasTail) {
        path.lineTo(rt, b - 9);
        // The tail: a swoop out to a point just past the corner, back in along the bottom.
        path.cubicTo(rt, b - 3.5, rt + 2.5, b - 0.6, rt + 6, b);
        path.cubicTo(rt + 2.5, b + 0.4, rt - 1, b + 0.2, rt - 4, b);
        path.lineTo(l + rr, b);
      } else {
        path.lineTo(rt, b - botNear);
        path.arcToPoint(Offset(rt - botNear, b), radius: Radius.circular(botNear));
        path.lineTo(l + rr, b);
      }
      path.arcToPoint(Offset(l, b - rr), radius: Radius.circular(rr));
      path.lineTo(l, t + rr);
      path.arcToPoint(Offset(l + rr, t), radius: Radius.circular(rr));
    } else {
      path.moveTo(rt - rr, t);
      path.lineTo(l + topNear, t);
      path.arcToPoint(Offset(l, t + topNear), radius: Radius.circular(topNear), clockwise: false);
      if (hasTail) {
        path.lineTo(l, b - 9);
        path.cubicTo(l, b - 3.5, l - 2.5, b - 0.6, l - 6, b);
        path.cubicTo(l - 2.5, b + 0.4, l + 1, b + 0.2, l + 4, b);
        path.lineTo(rt - rr, b);
      } else {
        path.lineTo(l, b - botNear);
        path.arcToPoint(Offset(l + botNear, b), radius: Radius.circular(botNear), clockwise: false);
        path.lineTo(rt - rr, b);
      }
      path.arcToPoint(Offset(rt, b - rr), radius: Radius.circular(rr), clockwise: false);
      path.lineTo(rt, t + rr);
      path.arcToPoint(Offset(rt - rr, t), radius: Radius.circular(rr), clockwise: false);
    }
    return path..close();
  }

  @override
  bool operator ==(Object other) =>
      other is TelegramBubbleBorder &&
      other.tailAtRight == tailAtRight &&
      other.joinedAbove == joinedAbove &&
      other.joinedBelow == joinedBelow &&
      other.tight == tight;

  @override
  int get hashCode => Object.hash(tailAtRight, joinedAbove, joinedBelow, tight);
}

/// A date or service line between messages: white 14sp text on a fully round, translucent pill.
class TelegramServicePill extends StatelessWidget {
  const TelegramServicePill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = TelegramChat.of(context);
    if (context.flatDesign) {
      final p = context.palette;
      final dark = Theme.of(context).brightness == Brightness.dark;
      return Center(
        child: Container(
          margin: const EdgeInsets.only(top: 6, bottom: 6),
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 3),
          decoration: BoxDecoration(
            color: dark ? p.card : p.card.withValues(alpha: .72),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: p.secondary,
              fontSize: AppText.small,
              height: 1.55,
            ),
          ),
        ),
      );
    }
    return Center(
      child: Container(
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: ShapeDecoration(color: style.service, shape: const StadiumBorder()),
        child: Text(
          text,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: TelegramChat.serviceSize,
            fontWeight: FontWeight.w500,
            height: 1.2,
          ),
        ),
      ),
    );
  }
}
