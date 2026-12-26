import 'package:shared_preferences/shared_preferences.dart';

/// The theme a person is still making, kept on this device so that closing
/// the studio loses nothing.
class ThemeDraftStore {
  const ThemeDraftStore();
  static const _key = 'buddy.theme_draft';

  Future<String?> read() async =>
      (await SharedPreferences.getInstance()).getString(_key);

  Future<void> write(String file) async =>
      (await SharedPreferences.getInstance()).setString(_key, file);

  Future<void> clear() async =>
      (await SharedPreferences.getInstance()).remove(_key);
}
