import 'dart:async';

import 'package:flutter/material.dart';

import '../../domain/models/bot.dart';
import 'pet.dart';
import 'pet_look.dart';

/// Decillion's own creature: whatever the admin gave the chat assistant
/// (Admin → Agents → Decillion, the same picture @decillion has in chats), or
/// the original one until they choose. Shared by the chat header, the
/// assistant button and the voice sheet, so changing it in one place changes
/// it everywhere (the Expo client's `useDecillionLook`).
abstract final class DecillionLook {
  /// Points at `users.dm_assistant`; the app wires it once it has a service.
  static Future<Bot?> Function()? fetch;

  static final ValueNotifier<PetLook?> look = ValueNotifier(null);
  static DateTime? _loadedAt;
  static Future<void>? _loading;

  static const _staleAfter = Duration(minutes: 10);

  /// Reads the assistant's avatar when it has not been read for ten minutes.
  static Future<void> ensureLoaded() {
    final at = _loadedAt;
    if (at != null && DateTime.now().difference(at) < _staleAfter) {
      return Future.value();
    }
    return _loading ??= _load().whenComplete(() => _loading = null);
  }

  static Future<void> _load() async {
    final read = fetch;
    if (read == null) return;
    try {
      final bot = await read();
      look.value = parsePetLook(bot?.avatar);
      _loadedAt = DateTime.now();
    } catch (_) {
      // Keep the creature it already has; try again the next time it is shown.
    }
  }

  /// Forget the look (signing out).
  static void clear() {
    look.value = null;
    _loadedAt = null;
  }
}

/// Decillion's creature, moving as its [mood] says.
class DecillionPet extends StatefulWidget {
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
  State<DecillionPet> createState() => _DecillionPetState();
}

class _DecillionPetState extends State<DecillionPet> {
  @override
  void initState() {
    super.initState();
    unawaited(DecillionLook.ensureLoaded());
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<PetLook?>(
    valueListenable: DecillionLook.look,
    builder: (context, look, _) => Pet(
      size: widget.size,
      mood: widget.mood,
      look: look,
      animated: widget.animated,
      interactive: widget.interactive,
      semanticLabel: widget.semanticLabel,
    ),
  );
}
