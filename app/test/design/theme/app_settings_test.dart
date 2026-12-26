import 'package:buddy/src/design/theme/app_settings.dart';
import 'package:buddy/src/design/customization/default_theme_packs.dart';
import 'package:buddy/src/design/customization/theme_pack.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('persists theme mode accent and palette in the local cache', () async {
    SharedPreferences.setMockInitialValues({});
    final first = AppSettingsController();
    await first.restore();
    expect(first.themeMode, ThemeMode.system);
    expect(first.accent, AppSettingsController.defaultAccent);
    expect(
      first.accent.toARGB32(),
      DefaultThemePacks.defaultPack.defaultPalette.accent.toARGB32(),
    );
    expect(DefaultThemePacks.defaultPack.defaultPalette.id, 'teal');
    // A fresh install (no palette id) lands on the default pack's first accent.
    expect(
      DefaultThemePacks.defaultPack
          .resolvePalette(paletteId: first.paletteId, accent: first.accent)
          .id,
      'teal',
    );

    first.setThemeMode(ThemeMode.dark);
    first.setPalette(
      const ThemePaletteOption(
        id: 'cyan',
        label: 'Cyan',
        accent: Color(0xFF00BCD4),
      ),
    );
    await first.flush();

    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getString(AppSettingsController.storageKey), isNotNull);

    final second = AppSettingsController();
    await second.restore();
    expect(second.themeMode, ThemeMode.dark);
    expect(second.accent.toARGB32(), const Color(0xFF00BCD4).toARGB32());
    expect(second.paletteId, 'cyan');
  });

  test('keeps defaults when the cached theme is unreadable', () async {
    SharedPreferences.setMockInitialValues({
      AppSettingsController.storageKey: '{not json',
    });
    final settings = AppSettingsController();
    await settings.restore();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.accent, AppSettingsController.defaultAccent);
  });

  test('accepts a 6-digit accent and an unknown mode as a no-op', () async {
    SharedPreferences.setMockInitialValues({
      AppSettingsController.storageKey: '{"mode":"sepia","accent":"00bcd4"}',
    });
    final settings = AppSettingsController();
    await settings.restore();
    expect(settings.themeMode, ThemeMode.system);
    expect(settings.accent.toARGB32(), const Color(0xFF00BCD4).toARGB32());
  });

  test('the accent of a theme changes with the theme', () {
    final settings = AppSettingsController()
      ..syncPaletteToPack(DefaultThemePacks.sky);
    expect(settings.paletteId, 'teal');
    settings.syncPaletteToPack(DefaultThemePacks.paper);
    expect(settings.paletteId, Accents.warmGrey);
  });

  test('an accent the person picked stays in every theme', () {
    final settings = AppSettingsController()
      ..syncPaletteToPack(DefaultThemePacks.sky)
      ..setPalette(Accents.byId('pink')!);
    for (final pack in DefaultThemePacks.all) {
      settings.syncPaletteToPack(pack);
      expect(settings.paletteId, 'pink', reason: pack.id);
    }
  });

  test('an accent from an older version gives the closest one', () {
    final settings = AppSettingsController()
      ..setPalette(
        const ThemePaletteOption(
          id: 'violet',
          label: 'Violet',
          accent: Color(0xFF8B7BFF),
        ),
      )
      ..syncPaletteToPack(DefaultThemePacks.sky);
    expect(settings.paletteId, Accents.nearest(const Color(0xFF8B7BFF)).id);
  });
}
