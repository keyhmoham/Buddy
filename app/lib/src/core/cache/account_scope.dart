import 'package:crypto/crypto.dart';

/// Which account's data on this device is current, for what is kept outside the database (`AccountFiles`).
abstract final class AccountScope {
  static String? _id;

  /// A short stable folder name for the current account; `none` while nobody is signed in.
  static String get folder => _id == null ? 'none' : folderOf(_id!);

  static String folderOf(String accountId) => sha256.convert(accountId.codeUnits).toString().substring(0, 16);

  static void set(String? accountId) => _id = accountId;
}
