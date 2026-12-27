import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';

/// The notes of a space's agents: the shared ones, or with `agent` those that
/// one keeps for itself.
typedef NotesOf = ({String space, String agent});

final spaceNotesProvider = AsyncNotifierProvider.autoDispose.family<SpaceNotes, String, NotesOf>(SpaceNotes.new);

class SpaceNotes extends AsyncNotifier<String> {
  SpaceNotes(this.of);
  final NotesOf of;

  Future<Map<String, dynamic>> _files(String operation, [Map<String, dynamic> more = const {}]) async => asJsonMap(
    await ref
        .read(buddyServiceProvider)
        .invokeAction(
          'spaces',
          'sandbox_files',
          body: {
            'space': of.space,
            'operation': operation,
            'path': of.agent.isEmpty ? 'AGENTS.md' : '.decillion/agents/${of.agent}/AGENTS.md',
            ...more,
          },
          timeout: const Duration(minutes: 5),
        ),
  );

  @override
  Future<String> build() async {
    final read = await _files('read');
    // Only notes that are not there yet start empty. Any other failure is
    // said: saving over notes that could not be read would lose them.
    if (read['ok'] == false && read['missing'] != true) throw Exception('${read['error'] ?? ''}');
    return '${read['content'] ?? read['data'] ?? ''}';
  }

  Future<void> save(String text) async {
    final out = await _files('write', {'content': text});
    if (out['ok'] == false) throw Exception('${out['error'] ?? ''}');
    if (ref.mounted) state = AsyncData(text);
  }
}
