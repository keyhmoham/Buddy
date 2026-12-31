/// The pages of the settings. The name of each is its address, `/settings/…`.
enum SettingsPane {
  account,
  profile,
  appearance,
  wallet,
  assistant,
  connections,
  messengers,
  agents,
  notifications,
  privacy,
  devices,
  storage,
  about;

  /// The page that a wide window shows beside the list until one is chosen.
  static const first = appearance;

  static SettingsPane? named(String name) => values.asNameMap()[name];
}
