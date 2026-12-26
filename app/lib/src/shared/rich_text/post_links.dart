import 'package:flutter/material.dart';

/// What a post links to inside the app. The app points [openAccount] at its
/// profile panel once it has one, so a forwarded post's author opens from
/// wherever the post shows (the feed, a chat).
abstract final class PostLinks {
  static void Function(BuildContext context, String accountId, String handle)?
      openAccount;

  /// Opens the profile of [accountId] (known as [handle]) when the app can.
  static void open(BuildContext context, String accountId, String handle) {
    if (accountId.isEmpty) return;
    openAccount?.call(context, accountId, handle);
  }
}
