import 'package:flutter/material.dart';

extension ContextFeedback on BuildContext {
  /// Tells the person [message] in a line at the bottom; nothing where no page
  /// is around to show it. [action] is a button in it.
  void showMessage(String message, {({String label, VoidCallback onPressed})? action}) =>
      ScaffoldMessenger.maybeOf(this)?.showSnackBar(_line(message, action));

  /// [showMessage] for after a wait: taken before it, it still tells once this
  /// widget is gone.
  void Function(String message) get messenger {
    final shows = ScaffoldMessenger.maybeOf(this);
    return (message) => shows?.showSnackBar(_line(message));
  }
}

SnackBar _line(String message, [({String label, VoidCallback onPressed})? action]) => SnackBar(
  content: Text(message),
  behavior: SnackBarBehavior.floating,
  action: action == null ? null : SnackBarAction(label: action.label, onPressed: action.onPressed),
);

extension StateFeedback on State {
  /// [ContextFeedback.showMessage] after a wait: nothing once the page is gone.
  void say(String message) {
    if (mounted) context.showMessage(message);
  }
}
