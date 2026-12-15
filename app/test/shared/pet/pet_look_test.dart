import 'package:buddy/src/shared/pet/pet_look.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('parsePetLook', () {
    test('reads the avatar strings the node ships for its sample agents', () {
      final look = parsePetLook('pet:v1:ocean.antenna.sleepy.glasses.belly')!;
      expect(look.color, 'ocean');
      expect(look.topper, 'antenna');
      expect(look.eyes, 'sleepy');
      expect(look.accessory, 'glasses');
      expect(look.pattern, 'belly');
    });

    test('reads a look made before accessories and patterns existed', () {
      final look = parsePetLook('pet:v1:berry.bow.wide')!;
      expect(look.color, 'berry');
      expect(look.accessory, 'none');
      expect(look.pattern, 'none');
    });

    test('falls back to the defaults for what it does not know', () {
      final look = parsePetLook('pet:v1:neon.horn.huge.crown.stripes')!;
      expect(look, defaultPetLook.copyWith(accessory: 'none', pattern: 'none'));
    });

    test('knows the seasonal hats', () {
      expect(parsePetLook('pet:v1:mint.sprout.round.santa.none')!.accessory,
          'santa');
    });

    test('is null for a picture id or nothing', () {
      expect(parsePetLook(null), isNull);
      expect(parsePetLook(''), isNull);
      expect(parsePetLook('0197a1b2-file-id'), isNull);
    });
  });

  test('encodes to the text the Expo client writes', () {
    const look = PetLook(
      color: 'grape',
      topper: 'ears',
      eyes: 'round',
      accessory: 'headphones',
      pattern: 'none',
    );
    expect(encodePetLook(look), 'pet:v1:grape.ears.round.headphones.none');
    expect(parsePetLook(encodePetLook(look)), look);
  });

  test('a surprise differs from the look it replaces', () {
    var look = defaultPetLook;
    for (var i = 0; i < 50; i++) {
      final next = randomPetLook(look);
      expect(next, isNot(look));
      look = next;
    }
  });
}
