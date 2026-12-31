import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tooti/src/domain/models/bot.dart';
import 'package:tooti/src/shared/pet/parrot_painter.dart';
import 'package:tooti/src/shared/pet/pet.dart';
import 'package:tooti/src/shared/pet/pet_look.dart';
import 'package:tooti/src/shared/widgets/bot_avatar.dart';

Widget _host(Widget child) => ProviderScope(
  child: MaterialApp(
    home: Scaffold(body: Center(child: child)),
  ),
);

void main() {
  setUp(() => Pet.motionEnabled = true);
  tearDown(() => Pet.motionEnabled = false);

  testWidgets('every mood, topper, accessory, pattern and eyes draws', (tester) async {
    for (final mood in PetMood.values) {
      for (final topper in petToppers) {
        for (final acc in [...petAccessories, ...petSeasonal]) {
          for (final pattern in petPatterns) {
            for (final eyes in petEyes) {
              await tester.pumpWidget(
                _host(
                  Pet(
                    size: 96,
                    mood: mood,
                    look: PetLook(
                      color: 'sky',
                      topper: topper.id,
                      eyes: eyes.id,
                      accessory: acc.id,
                      pattern: pattern.id,
                    ),
                  ),
                ),
              );
              await tester.pump(const Duration(milliseconds: 1200));
              expect(tester.takeException(), isNull);
            }
          }
        }
      }
    }
  });

  testWidgets('blinks now and then, and never when asleep', (tester) async {
    await tester.pumpWidget(_host(const Pet(size: 80, look: PetLook())));
    // First blink after 900 ms: mid-blink the eyes are squashed.
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump(const Duration(milliseconds: 60));
    final paint = tester.widget<CustomPaint>(find.descendant(of: find.byType(Pet), matching: find.byType(CustomPaint)));
    expect((paint.painter! as ParrotPainter).eyeOpen, lessThan(0.5));
    await tester.pumpWidget(_host(const SizedBox()));

    await tester.pumpWidget(_host(const Pet(size: 80, mood: PetMood.sleeping, animated: true)));
    await tester.pump(const Duration(seconds: 6));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(_host(const SizedBox()));
  });

  testWidgets('a tap makes it happy for a moment', (tester) async {
    await tester.pumpWidget(_host(const Pet(size: 80, interactive: true)));
    await tester.tap(find.byType(Pet));
    await tester.pump(const Duration(milliseconds: 300));
    expect(tester.takeException(), isNull);
    await tester.pump(const Duration(milliseconds: 1600));
    await tester.pumpWidget(_host(const SizedBox()));
  });

  testWidgets('an agent whose avatar is a look shows its creature', (tester) async {
    await tester.pumpWidget(
      _host(
        const BotAvatar(
          bot: Bot(
            id: 'a1',
            ownerId: '',
            accountId: 'acc1',
            name: 'Researcher',
            vmType: '',
            status: '',
            avatar: 'pet:v1:sky.antenna.wide.glasses.none',
          ),
          size: 48,
        ),
      ),
    );
    expect(find.byType(Pet), findsOneWidget);
    await tester.pumpWidget(_host(const SizedBox()));
  });

  testWidgets('an agent without an avatar wears a stable creature', (tester) async {
    await tester.pumpWidget(
      _host(
        const BotAvatar(
          bot: Bot(id: 'a2', ownerId: '', accountId: 'acc2', name: 'Data Analyst', vmType: '', status: ''),
          size: 48,
        ),
      ),
    );
    expect(find.byType(Pet), findsOneWidget);
    expect(find.text('DA'), findsNothing);
    expect(petLookFor('a2'), petLookFor('a2'));
  });

  test("the app guesses the creature the node would send (same hash, same order)", () {
    // Printed by the node's persona.PetFor; the two must never drift apart.
    expect(petLookFor('acc1').encoded, 'pet:v1:sky.sprout.round.none.belly');
    expect(petLookFor('0194a3c2-1f00-7000-8000-000000000001').encoded, 'pet:v1:berry.ears.sleepy.none.belly');
    expect(petLookFor('reality checker').encoded, 'pet:v1:mint.ears.wide.headphones.none');
    expect(petLookFor('é').encoded, 'pet:v1:sky.ears.sleepy.glasses.belly');
  });

  testWidgets('the same agent wears the same creature on every screen', (tester) async {
    // Profile, chat header and bubble all know the account id (the bot id differs or is missing).
    final faces = <Widget>[
      BotAvatar.fromFields(id: 'bot-1', accountId: 'acc1', name: 'Reality Checker', size: 48),
      BotAvatar.fromFields(id: 'acc1', accountId: 'acc1', name: 'Reality Checker', size: 48),
      BotAvatar(
        bot: const Bot(id: '', ownerId: '', accountId: 'acc1', name: 'Reality  Checker', vmType: '', status: ''),
      ),
      // What the node sends is what is drawn, whichever screen holds it.
      BotAvatar.fromFields(id: 'x', name: 'Reality Checker', avatar: petLookFor('acc1').encoded, size: 48),
    ];
    final looks = <PetLook>[];
    for (final f in faces) {
      await tester.pumpWidget(_host(f));
      looks.add(tester.widget<Pet>(find.byType(Pet)).look!);
    }
    expect(looks.toSet().length, 1);
  });

  testWidgets('the built-in assistant is the accent-coloured original, never a fixed creature', (tester) async {
    await tester.pumpWidget(
      _host(
        const BotAvatar(
          // Renamed on purpose: it is known by its built-in image, not by its name.
          bot: Bot(
            id: 'b',
            ownerId: '',
            accountId: 'a',
            name: 'Anything',
            vmType: '',
            status: '',
            imageRef: 'decillion.wasm',
          ),
          size: 48,
        ),
      ),
    );
    expect(tester.widget<Pet>(find.byType(Pet)).look, isNull);
  });
}
