/// The app's six text sizes. Every `fontSize` in the app is one of these; see
/// `test/ui/design_rules_test.dart`.
abstract final class AppText {
  /// The title of a tab: Chats, Explore, You.
  static const title = 24.0;

  /// The title of a page, sheet or dialog.
  static const heading = 20.0;

  /// A name at the top of something, a letter in an avatar.
  static const lead = 16.0;

  /// What is read: row titles, messages, fields.
  static const body = 15.0;

  /// The second line of a row, tabs, section titles, buttons.
  static const label = 13.0;

  /// Tab bar names, badges, times in bubbles. Nothing is smaller.
  static const small = 12.0;
}
