import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/my_places.dart';
import 'pet.dart';
import 'pet_look.dart';

/// Decillion's own creature: whatever the admin gave the chat assistant
/// (Admin → Agents → Decillion, the same picture @decillion has in chats), or
/// null for the original one until they choose. The chat header, the assistant
/// button and the voice sheet show it, so changing it in one place changes it
/// everywhere.
final decillionLookProvider = Provider<PetLook?>((ref) => parsePetLook(ref.watch(assistantProvider).value?.avatar));

/// Decillion's creature, moving as its [mood] says.
class DecillionPet extends ConsumerWidget {
  const DecillionPet({
    super.key,
    required this.size,
    this.mood = PetMood.idle,
    this.interactive = false,
    this.animated = true,
    this.semanticLabel = 'Decillion',
  });

  final double size;
  final PetMood mood;
  final bool interactive;
  final bool animated;
  final String semanticLabel;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Pet(
    size: size,
    mood: mood,
    look: ref.watch(decillionLookProvider),
    animated: animated,
    interactive: interactive,
    semanticLabel: semanticLabel,
  );
}
