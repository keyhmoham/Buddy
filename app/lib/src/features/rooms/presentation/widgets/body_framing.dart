import 'package:flutter/widgets.dart';

/// How a host's own message body (a network's text, photo, video) sits in its bubble, as in Telegram.
enum BodyFraming {
  /// Drawn as given, inside the bubble's padding.
  none,

  /// Plain text only: the time rides at the end of its last line, so the bubble is only as wide as its text.
  plain,

  /// A picture or video alone: no bubble, only soft corners with the time on the picture.
  mediaOnly,

  /// A picture or video with words: the media fills the bubble's top edge to edge, the words sit below it.
  mediaTop,
}

/// Given to a body drawn with [BodyFraming.plain]: where its time goes. The text reserves [reserve] at the end of
/// its last line and draws [stamp] over that space.
class BubbleStamp extends InheritedWidget {
  const BubbleStamp({super.key, required this.reserve, required this.stamp, required super.child});

  final double reserve;
  final Widget stamp;

  static BubbleStamp? maybeOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<BubbleStamp>();

  @override
  bool updateShouldNotify(BubbleStamp old) => reserve != old.reserve;
}
