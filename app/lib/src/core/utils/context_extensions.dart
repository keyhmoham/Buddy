import 'package:flutter/material.dart';

extension ContextFeedback on BuildContext {
  /// Tells the person [message] in a line at the bottom; nothing where no page
  /// is around to show it.
  void showMessage(String message) =>
      ScaffoldMessenger.maybeOf(this)?.showSnackBar(
        SnackBar(content: Text(message), behavior: SnackBarBehavior.floating),
      );
}

extension StateFeedback on State {
  /// [ContextFeedback.showMessage] after a wait: nothing once the page is gone.
  void say(String message) {
    if (mounted) context.showMessage(message);
  }
}
