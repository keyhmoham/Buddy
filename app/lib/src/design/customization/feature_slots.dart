/// Stable feature slot ids themes may place. Unknown ids are ignored.
abstract final class FeatureSlots {
  /// The Decillion (Buddy) assistant's chat / desk page. The phone home's
  /// first tab and the tab it opens on. It is deliberately not in [known]:
  /// it is part of the app, not something a theme places, reorders or hides.
  static const homeAssistant = 'home.assistant';
  static const homeChats = 'home.chats';
  static const homeExplore = 'home.explore';
  static const homeYou = 'home.you';
  static const homeComposer = 'home.composer';
  static const homeWideLeft = 'home.wide.left';
  static const homeWideCenter = 'home.wide.center';
  static const homeWideRight = 'home.wide.right';

  static const workspaceRail = 'workspace.rail';
  static const workspaceHeader = 'workspace.header';
  static const workspaceMain = 'workspace.main';
  static const workspacePanels = 'workspace.panels';

  static const storeLibrary = 'store.library';
  static const storeDiscover = 'store.discover';
  static const storeThemes = 'store.themes';

  static const settingsAppearance = 'settings.appearance';
  static const settingsAccount = 'settings.account';
  static const settingsNotifications = 'settings.notifications';
  static const settingsAdvanced = 'settings.advanced';

  static const profileStore = 'profile.store';
  static const profileWallet = 'profile.wallet';
  static const profileSettings = 'profile.settings';
  static const profileAdmin = 'profile.admin';

  static const settingsPersonal = 'settings.personal';
  static const settingsAgents = 'settings.agents';
  static const settingsPrivacy = 'settings.privacy';
  static const settingsAbout = 'settings.about';

  static const profileDevices = 'profile.devices';
  static const profileDeveloper = 'profile.developer';

  /// The groups of the settings, in the order of the app's own design.
  static const settings = <String>[
    settingsAccount,
    settingsPersonal,
    settingsAgents,
    settingsPrivacy,
    settingsAbout,
  ];

  /// The entries of the account's menu, in the order of the app's own design.
  static const profile = <String>[
    profileWallet,
    profileSettings,
    profileDevices,
    profileDeveloper,
    profileAdmin,
  ];

  static const known = <String>{
    homeChats,
    homeExplore,
    homeYou,
    homeComposer,
    homeWideLeft,
    homeWideCenter,
    homeWideRight,
    workspaceRail,
    workspaceHeader,
    workspaceMain,
    workspacePanels,
    storeLibrary,
    storeDiscover,
    storeThemes,
    settingsAppearance,
    settingsAccount,
    settingsNotifications,
    settingsAdvanced,
    profileStore,
    profileWallet,
    profileSettings,
    profileAdmin,
    settingsPersonal,
    settingsAgents,
    settingsPrivacy,
    settingsAbout,
    profileDevices,
    profileDeveloper,
  };

  static bool isKnown(String id) => known.contains(id);

  /// Built-in slots or theme islands (`island.*`) shell lists may place.
  static bool isPlaceable(String id) =>
      isKnown(id) || id.startsWith('island.');
}

