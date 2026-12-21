import 'dart:async';

import 'package:crypto/crypto.dart';

/// Which account's data on this device is current, for the caches that live outside the database (the
/// picture and file folders): each keeps its files under a folder named for the account, and a sign-out
/// removes that folder, so nothing one account opened is ever served to another.
class AccountScope {
  AccountScope._();

  static String? _id;
  static final _wipeHooks = <FutureOr<void> Function(String folder)>[];

  /// A short stable folder name for the current account; `none` while nobody is signed in.
  static String get folder => _id == null ? 'none' : folderOf(_id!);

  static String folderOf(String accountId) => sha256.convert(accountId.codeUnits).toString().substring(0, 16);

  static void set(String? accountId) => _id = accountId;

  /// Runs [hook] with an account's folder name when that account is signed out (delete its files).
  static void onWipe(FutureOr<void> Function(String folder) hook) => _wipeHooks.add(hook);

  static Future<void> wiped(String accountId) async {
    final f = folderOf(accountId);
    for (final h in List.of(_wipeHooks)) {
      try {
        await h(f);
      } catch (_) {}
    }
  }
}
