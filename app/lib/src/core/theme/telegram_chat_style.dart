import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Chat message look of Telegram for Android: bubble outline, tail, colours and sizes.
///
/// The numbers come from the Telegram Android sources (ChatMessageCell, MessageDrawable.generatePath,
/// Theme, the stock "Blue" light theme and the "Dark Blue" theme). Telegram's service-pill colour is
/// computed from the wallpaper there; here it is a fixed translucent dark, which is an approximation.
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

  static const light = TelegramChat._(
    dark: false,
    bubbleIn: Color(0xFFFFFFFF),
    bubbleOut: Color(0xFFEFFFDE),
    textIn: Color(0xFF000000),
    textOut: Color(0xFF000000),
    timeIn: Color(0xFFA1AAB3),
    timeOut: Color(0xFF70B15C),
    linkIn: Color(0xFF2678B6),
    linkOut: Color(0xFF2678B6),
    checkOut: Color(0xFF5DB050),
    nameIn: Color(0xFF298ACF),
    nameOut: Color(0xFF55AB4F),
    lineIn: Color(0xFF599FD8),
    lineOut: Color(0xFF6EB969),
    seekIn: Color(0xFFDEE5EB),
    seekOut: Color(0xFFBBE3AC),
    fillIn: Color(0xFF229AF0),
    fillOut: Color(0xFF78C272),
    fileIn: Color(0xFFEBF0F5),
    fileOut: Color(0xFFDAF5C3),
    service: Color(0x66000000),
  );

  static const night = TelegramChat._(
    dark: true,
    bubbleIn: Color(0xFF232E3B),
    bubbleOut: Color(0xFF3E618A),
    textIn: Color(0xFFFAFAFA),
    textOut: Color(0xFFFAFAFA),
    timeIn: Color(0xD98091A0),
    timeOut: Color(0xFF8FBCDF),
    linkIn: Color(0xFF79C4FC),
    linkOut: Color(0xFF9ACDFF),
    checkOut: Color(0xFF87C7FF),
    nameIn: Color(0xFF79C4FC),
    nameOut: Color(0xFF9ACDFF),
    lineIn: Color(0xFF79C4FC),
    lineOut: Color(0xFF9ACDFF),
    seekIn: Color(0xFF5D6F80),
    seekOut: Color(0xE66591C3),
    fillIn: Color(0xFF64B5EF),
    fillOut: Color(0xFF86C4FB),
    fileIn: Color(0xFF2F3C4A),
    fileOut: Color(0xFF47709A),
    service: Color(0x82354251),
  );

  static TelegramChat of(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? night : light;

  Color bubble(bool mine) => mine ? bubbleOut : bubbleIn;
  Color text(bool mine) => mine ? textOut : textIn;
  Color time(bool mine) => mine ? timeOut : timeIn;
  Color link(bool mine) => mine ? linkOut : linkIn;
  Color name(bool mine) => mine ? nameOut : nameIn;
  Color line(bool mine) => mine ? lineOut : lineIn;
  Color seek(bool mine) => mine ? seekOut : seekIn;
  Color fill(bool mine) => mine ? fillOut : fillIn;
  Color file(bool mine) => mine ? fileOut : fileIn;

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
  static const double radius = 17; // bubble corner
  static const double near = 6; // corner on the side a run of messages is joined on
  static const double mediaRadius = 15; // a photo inside a bubble
  static const double textSize = 16;
  static const double nameSize = 14;
  static const double timeSize = 12;
  static const double serviceSize = 14;
  static const double voiceButton = 44;

  /// Space the text keeps from the bubble's edges. The tail's side is wider in Telegram only by the tail itself,
  /// which here is drawn outside the box.
  static const EdgeInsets padding = EdgeInsets.fromLTRB(11, 7, 11, 6);

  /// The widest a bubble gets on a screen [width] dp wide.
  static double maxBubble(double width) => (width - 80).clamp(240.0, 480.0);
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
  });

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
    final topNear = cap(joinedAbove ? n : r);
    final botNear = cap(joinedBelow ? n : r);
    final rr = cap(r);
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
      other.joinedBelow == joinedBelow;

  @override
  int get hashCode => Object.hash(tailAtRight, joinedAbove, joinedBelow);
}

/// A date or service line between messages: white 14sp text on a fully round, translucent pill.
class TelegramServicePill extends StatelessWidget {
  const TelegramServicePill(this.text, {super.key});

  final String text;

  @override
  Widget build(BuildContext context) {
    final style = TelegramChat.of(context);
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
