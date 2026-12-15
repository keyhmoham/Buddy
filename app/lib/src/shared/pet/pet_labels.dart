import '../../../l10n/app_localizations.dart';

/// The translated name of a creature option, by group and id (the English
/// labels live in pet_look.dart, as in the Expo client).
String petOptionLabel(AppLocalizations l, String group, String id) =>
    switch ((group, id)) {
      ('color', 'mint') => l.petColorMint,
      ('color', 'sky') => l.petColorSky,
      ('color', 'grape') => l.petColorGrape,
      ('color', 'berry') => l.petColorBerry,
      ('color', 'sunset') => l.petColorSunset,
      ('color', 'honey') => l.petColorHoney,
      ('color', 'ocean') => l.petColorOcean,
      ('color', 'slate') => l.petColorSlate,
      ('topper', 'sprout') => l.petTopperSprout,
      ('topper', 'antenna') => l.petTopperAntenna,
      ('topper', 'ears') => l.petTopperEars,
      ('topper', 'bow') => l.petTopperBow,
      ('topper', 'none') => l.petTopperNone,
      ('eyes', 'round') => l.petEyesRound,
      ('eyes', 'wide') => l.petEyesWide,
      ('eyes', 'sleepy') => l.petEyesSleepy,
      ('accessory', 'none') => l.petAccNone,
      ('accessory', 'glasses') => l.petAccGlasses,
      ('accessory', 'headphones') => l.petAccHeadphones,
      ('accessory', 'scarf') => l.petAccScarf,
      ('accessory', 'cap') => l.petAccCap,
      ('accessory', 'santa') => l.petAccSanta,
      ('accessory', 'witch') => l.petAccWitch,
      ('accessory', 'party') => l.petAccParty,
      ('pattern', 'none') => l.petPatternNone,
      ('pattern', 'spots') => l.petPatternSpots,
      ('pattern', 'belly') => l.petPatternBelly,
      _ => id,
    };
