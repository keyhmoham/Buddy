import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/live/live_event.dart';
import '../../../../core/live/live_reader.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../tools/presentation/connect/mcp_login_card.dart';
import '../../../../data/providers.dart';

/// What the person's own chat with Decillion waits for.
typedef BrainStatus = ({bool thinking, List<LoginCard> logins});

/// Read again when an answer is stored; that one is being written comes by
/// itself.
final brainStatusProvider = NotifierProvider.autoDispose<BrainStatusNotifier, BrainStatus>(BrainStatusNotifier.new);

class BrainStatusNotifier extends Notifier<BrainStatus> {
  @override
  BrainStatus build() {
    final me = ref.watch(accountIdProvider), live = ref.watch(liveProvider);
    final reader = LiveReader(live, LiveInterest(const {'direct'}, among: {me}), _read, unheard: const Duration(seconds: 4));
    final answers = live.listen(LiveInterest(const {'answers'}, among: {me}), (e) {
      if (!e.isEverything) state = (thinking: (e.data['writers'] as List? ?? const []).isNotEmpty, logins: state.logins);
    });
    ref
      ..onDispose(reader.close)
      ..onDispose(answers.cancel);
    unawaited(Future.microtask(reader.refresh));
    return (thinking: false, logins: const []);
  }

  Future<void> _read() async {
    try {
      final chat = await ref.read(buddyServiceProvider).dmListSelf();
      if (!ref.mounted) return;
      final working = chat['agents_working'];
      var logins = const <LoginCard>[];
      for (final m in chat['messages'] as List? ?? const []) {
        final proposal = m is Map ? m['proposal'] : null;
        final cards = proposal is Map ? loginCardsOf(proposal['cards']) : const <LoginCard>[];
        // The newest answer's cards stay until the person has signed in.
        if (cards.isNotEmpty) logins = cards;
      }
      state = (thinking: working is List && working.isNotEmpty, logins: logins);
    } catch (_) {
      // What is shown stays until the next change.
    }
  }
}

/// In the chat with Decillion: that it thinks, and the apps its newest answer
/// asks to sign in to.
class BrainStatusBar extends ConsumerWidget {
  const BrainStatusBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:thinking, :logins) = ref.watch(brainStatusProvider);
    if (!thinking && logins.isEmpty) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (thinking)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 4)),
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
                SizedBox(width: context.space(10)),
                Text(context.l10n.decillionAssistantIsThinking,
                    style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        for (final login in logins)
          Card(
            margin: context.insets(const EdgeInsets.fromLTRB(12, 6, 12, 6)),
            child: Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 14, 12)),
              child: McpLoginCardView(
                key: ValueKey('login:${login.bot}'),
                service: ref.read(buddyServiceProvider),
                card: login,
              ),
            ),
          ),
      ],
    );
  }
}
