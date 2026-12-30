import 'dart:convert';
import 'dart:math' as math;
import 'dart:ui' show Color;

/// What a creature looks like, kept as a short string in the avatar field of
/// the thing it stands for (an agent, Decillion itself): ported one to one from
/// the Expo client's `ui/pet/petLook.ts`, so both clients read and write the
/// same text and the node needs no new field:
///
///     pet:v1:<colour>.<topper>.<eyes>[.<accessory>.<pattern>]
///
/// The last two parts are optional, so a look made before they existed still
/// reads. Anything unknown falls back to a default, so a look made by a newer
/// app still draws in an older one.

class PetOption {
  const PetOption(this.id, this.label);
  final String id;
  final String label;
}

class PetColor extends PetOption {
  const PetColor(super.id, super.label, this.color);
  final Color color;
}

const petColors = <PetColor>[
  PetColor('mint', 'Mint', Color(0xFF187A52)),
  PetColor('sky', 'Sky', Color(0xFF2A8FBF)),
  PetColor('grape', 'Grape', Color(0xFF7A55D1)),
  PetColor('berry', 'Berry', Color(0xFFC2418A)),
  PetColor('sunset', 'Sunset', Color(0xFFE0663A)),
  PetColor('honey', 'Honey', Color(0xFFC9901A)),
  PetColor('ocean', 'Ocean', Color(0xFF2F5FC4)),
  PetColor('slate', 'Slate', Color(0xFF56677A)),
];

const petToppers = <PetOption>[
  PetOption('sprout', 'Sprout'),
  PetOption('antenna', 'Antenna'),
  PetOption('ears', 'Ears'),
  PetOption('bow', 'Bow'),
  PetOption('none', 'None'),
];

const petEyes = <PetOption>[PetOption('round', 'Round'), PetOption('wide', 'Wide'), PetOption('sleepy', 'Sleepy')];

const petAccessories = <PetOption>[
  PetOption('none', 'None'),
  PetOption('glasses', 'Glasses'),
  PetOption('headphones', 'Headphones'),
  PetOption('scarf', 'Scarf'),
  PetOption('cap', 'Cap'),
];

/// Seasonal hats: not offered to people making their own creature, only in the
/// admin's form, so Decillion itself can wear one for a season.
const petSeasonal = <PetOption>[
  PetOption('santa', 'Santa hat'),
  PetOption('witch', 'Witch hat'),
  PetOption('party', 'Party hat'),
];

const petPatterns = <PetOption>[PetOption('none', 'Plain'), PetOption('spots', 'Spots'), PetOption('belly', 'Belly')];

class PetLook {
  const PetLook({
    this.color = 'mint',
    this.topper = 'sprout',
    this.eyes = 'round',
    this.accessory = 'none',
    this.pattern = 'none',
  });

  final String color;
  final String topper;
  final String eyes;
  final String accessory;
  final String pattern;

  PetLook copyWith({String? color, String? topper, String? eyes, String? accessory, String? pattern}) => PetLook(
    color: color ?? this.color,
    topper: topper ?? this.topper,
    eyes: eyes ?? this.eyes,
    accessory: accessory ?? this.accessory,
    pattern: pattern ?? this.pattern,
  );

  /// The avatar string this look is stored as.
  String get encoded => '$_prefix$color.$topper.$eyes.$accessory.$pattern';

  @override
  bool operator ==(Object other) => other is PetLook && other.encoded == encoded;

  @override
  int get hashCode => encoded.hashCode;
}

const defaultPetLook = PetLook();

const _prefix = 'pet:v1:';

Color petColorOf(String id) => (petColors.where((c) => c.id == id).firstOrNull ?? petColors.first).color;

bool isPetAvatar(String? value) => value != null && value.startsWith(_prefix);

/// A look from an avatar string, or null when it is not one (a photo's id,
/// nothing).
PetLook? parsePetLook(String? value) {
  if (!isPetAvatar(value)) return null;
  final parts = value!.substring(_prefix.length).split('.');
  String at(int i) => i < parts.length ? parts[i] : '';
  String known(List<PetOption> list, String id, String fallback) => list.any((o) => o.id == id) ? id : fallback;
  return PetLook(
    color: petColors.any((c) => c.id == at(0)) ? at(0) : defaultPetLook.color,
    topper: known(petToppers, at(1), defaultPetLook.topper),
    eyes: known(petEyes, at(2), defaultPetLook.eyes),
    accessory: known([...petAccessories, ...petSeasonal], at(3), 'none'),
    pattern: known(petPatterns, at(4), 'none'),
  );
}

/// A surprise, different from [not] where there is a choice.
PetLook randomPetLook([PetLook? not, math.Random? random]) {
  final rng = random ?? math.Random();
  T pick<T>(List<T> list) => list[rng.nextInt(list.length)];
  for (var i = 0; i < 8; i++) {
    final look = PetLook(
      color: pick(petColors).id,
      topper: pick(petToppers).id,
      eyes: pick(petEyes).id,
      accessory: pick(petAccessories).id,
      pattern: pick(petPatterns).id,
    );
    if (not == null || look != not) return look;
  }
  return defaultPetLook;
}

/// The creature the node gives an agent nobody drew one for: FNV-1a (64 bit) of [seed], taken apart in the same
/// order as `persona.PetFor` in the node, so an app that has to guess agrees with a node that already said. BigInt
/// because the web build has no 64-bit integers.
PetLook petLookFor(String seed) {
  final mask = (BigInt.one << 64) - BigInt.one;
  final prime = BigInt.parse('1099511628211');
  var n = BigInt.parse('14695981039346656037');
  for (final byte in utf8.encode(seed)) {
    n = ((n ^ BigInt.from(byte)) * prime) & mask;
  }
  String pick(List<String> parts) {
    final len = BigInt.from(parts.length);
    final v = parts[(n % len).toInt()];
    n = n ~/ len;
    return v;
  }

  return PetLook(
    color: pick(const ['mint', 'sky', 'grape', 'berry', 'sunset', 'honey', 'ocean', 'slate']),
    topper: pick(const ['sprout', 'antenna', 'ears', 'bow', 'none']),
    eyes: pick(const ['round', 'wide', 'sleepy']),
    accessory: pick(const ['none', 'glasses', 'headphones', 'scarf', 'cap']),
    pattern: pick(const ['none', 'spots', 'belly']),
  );
}
