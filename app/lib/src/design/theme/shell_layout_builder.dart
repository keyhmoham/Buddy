import 'package:flutter/material.dart';

import '../tokens/app_icons.dart';
import '../tokens/buddy_tokens.dart';
import '../customization/shell_layout.dart';
import '../customization/theme_ui_spec.dart';

/// Resolves registered feature slots against a theme pack's shell spec.
///
/// Themes can only place widgets for [FeatureSlots.known] ids. Builders
/// supply the concrete feature widgets; unknown/missing slots are skipped.
class ShellSlotRegistry {
  ShellSlotRegistry(Map<String, WidgetBuilder> builders)
      : _builders = Map.unmodifiable(builders);

  final Map<String, WidgetBuilder> _builders;

  Widget? build(BuildContext context, String slot) {
    if (!FeatureSlots.isKnown(slot)) return null;
    final builder = _builders[slot];
    if (builder == null) return null;
    return builder(context);
  }

  List<Widget> buildAll(BuildContext context, Iterable<String> slots) {
    final out = <Widget>[];
    for (final slot in slots) {
      final child = build(context, slot);
      if (child != null) out.add(child);
    }
    return out;
  }
}

/// Reads [BuddyTokens.shell] for the active pack (defaults to Sky shell).
ShellLayoutSpec shellOf(BuildContext context) =>
    BuddyTokens.maybeOf(context)?.shell ?? const ShellLayoutSpec();

/// Label + icon metadata for known home phone tabs.
class ShellTabMeta {
  const ShellTabMeta(this.slot, this.label, this.icon);

  final String slot;
  final String label;
  final IconData icon;

  /// The phone home's fixed first tab: the Decillion assistant (chat / desk).
  static const assistant = ShellTabMeta(
    FeatureSlots.homeAssistant,
    'Assistant',
    AppIcons.spark,
  );

  static const home = <String, ShellTabMeta>{
    FeatureSlots.homeChats:
        ShellTabMeta(FeatureSlots.homeChats, 'Chats', AppIcons.messagesSquare),
    FeatureSlots.homeExplore: ShellTabMeta(
        FeatureSlots.homeExplore, 'Explore', AppIcons.search),
    FeatureSlots.homeYou:
        ShellTabMeta(FeatureSlots.homeYou, 'You', AppIcons.person),
  };

  static const settings = <String, ShellTabMeta>{
    FeatureSlots.settingsAppearance: ShellTabMeta(
        FeatureSlots.settingsAppearance,
        'Appearance',
        AppIcons.palette),
    FeatureSlots.settingsAccount: ShellTabMeta(
        FeatureSlots.settingsAccount, 'Account', AppIcons.person),
    FeatureSlots.settingsNotifications: ShellTabMeta(
        FeatureSlots.settingsNotifications,
        'Notifications',
        AppIcons.bell),
    FeatureSlots.settingsAdvanced: ShellTabMeta(
        FeatureSlots.settingsAdvanced, 'Advanced', AppIcons.filter),
  };
}

List<String> _enabled(BuildContext context, Iterable<String> slots) {
  final ui = BuddyTokens.maybeOf(context)?.ui;
  if (ui == null || ui.disabled.isEmpty) return slots.toList();
  return [for (final s in slots) if (!ui.isDisabled(s)) s];
}

/// Ordered settings section metas from the active shell.
List<ShellTabMeta> settingsSectionsOf(BuildContext context) {
  final sections = _enabled(context, shellOf(context).settings.resolvedSections);
  return [
    for (final id in sections)
      if (ShellTabMeta.settings[id] != null) ShellTabMeta.settings[id]!,
  ];
}

/// Ordered home phone tab metas from the active shell (built-ins + islands).
///
/// The assistant is no tab: the phone home shows it as a round button beside
/// the tab pill (opening a bottom sheet), whatever the theme's `phone_tabs`
/// or `disabled` list say, so it is dropped from the list here.
List<ShellTabMeta> homePhoneTabsOf(BuildContext context) {
  final ui = BuddyTokens.maybeOf(context)?.ui ?? const ThemeUiSpec();
  final tabs = _enabled(context, shellOf(context).home.resolvedPhoneTabs);
  final out = <ShellTabMeta>[];
  for (final id in tabs) {
    if (id == FeatureSlots.homeAssistant) continue;
    final builtin = ShellTabMeta.home[id];
    if (builtin != null) {
      out.add(builtin);
      continue;
    }
    final island = ui.islandFor(id);
    if (island != null && island.placement == ThemeIslandPlacement.homeTab) {
      out.add(ShellTabMeta(island.id, island.title, island.iconData));
    }
  }
  // Islands declared as home tabs but not yet listed in shell.phone_tabs.
  for (final island in ui.islandsFor(ThemeIslandPlacement.homeTab)) {
    if (out.any((t) => t.slot == island.id)) continue;
    out.add(ShellTabMeta(island.id, island.title, island.iconData));
  }
  return out;
}

/// Ordered profile menu entry slot ids from the active shell (+ theme islands).
List<String> profileEntriesOf(BuildContext context) {
  final ui = BuddyTokens.maybeOf(context)?.ui ?? const ThemeUiSpec();
  final entries = _enabled(context, shellOf(context).profile.resolvedEntries);
  final out = [...entries];
  for (final island in ui.islandsFor(ThemeIslandPlacement.profile)) {
    if (!out.contains(island.id)) out.add(island.id);
  }
  return out;
}
