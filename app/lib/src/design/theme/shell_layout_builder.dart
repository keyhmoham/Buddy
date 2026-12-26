import 'package:flutter/material.dart';

import '../customization/app_style.dart';
import '../customization/feature_slots.dart';
import '../customization/prop.dart';
import '../customization/props/layout_props.dart';
import '../customization/theme_ui_spec.dart';
import '../tokens/app_icons.dart';

/// The name and the icon of a place in the app.
class ShellTabMeta {
  const ShellTabMeta(this.slot, this.label, this.icon);

  final String slot;
  final String label;
  final IconData icon;

  static const home = <String, ShellTabMeta>{
    FeatureSlots.homeChats: ShellTabMeta(
      FeatureSlots.homeChats,
      'Chats',
      AppIcons.chat,
    ),
    FeatureSlots.homeExplore: ShellTabMeta(
      FeatureSlots.homeExplore,
      'Explore',
      AppIcons.compass,
    ),
    FeatureSlots.homeYou: ShellTabMeta(
      FeatureSlots.homeYou,
      'You',
      AppIcons.person,
    ),
  };
}

/// The places at the bottom of a phone, in the order of the theme, with the
/// pages the theme draws itself.
///
/// The assistant is none of them: it is the round button beside them, whatever
/// a theme says.
List<ShellTabMeta> homePhoneTabsOf(BuildContext context) {
  final ui = AppStyle.of(context).ui;
  return [
    for (final id in _places(
      context,
      LayoutProps.homeTabs,
      ThemeIslandPlacement.homeTab,
    ))
      if (id != FeatureSlots.homeAssistant)
        if (ShellTabMeta.home[id] case final place?)
          place
        else if (ui.islandFor(id) case final island?
            when island.placement == ThemeIslandPlacement.homeTab)
          ShellTabMeta(island.id, island.title, island.iconData),
  ];
}

/// The sections of the settings in the order of the theme.
List<String> settingsSectionsOf(BuildContext context) => _places(
  context,
  LayoutProps.settingsSections,
  ThemeIslandPlacement.settings,
);

/// The entries of the You page in the order of the theme.
List<String> profileEntriesOf(BuildContext context) => _places(
  context,
  LayoutProps.profileEntries,
  ThemeIslandPlacement.profile,
);

/// What [prop] lists, and at its end the pages of the theme that belong there
/// and that it does not list.
List<String> _places(
  BuildContext context,
  OrderProp prop,
  ThemeIslandPlacement placement,
) {
  final style = AppStyle.of(context), ui = style.ui;
  return {
    for (final id in style(prop))
      if (prop.order.required.contains(id) || !ui.isDisabled(id)) id,
    for (final island in ui.islandsFor(placement)) island.id,
  }.toList();
}
