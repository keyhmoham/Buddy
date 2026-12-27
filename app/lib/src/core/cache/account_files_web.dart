/// The browser keeps pictures and files in its own cache: the app has none.
abstract final class AccountFiles {
  static Future<void> delete(String accountId) async {}
  static Future<int> size(String accountId) async => 0;
}
