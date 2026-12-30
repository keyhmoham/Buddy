import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/brand/brand.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/live/live_event.dart';
import '../../../../data/providers.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/widgets/glass_surface.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../tools/presentation/connect/mcp_login_card.dart';

/// What the person's own chat with Decillion waits for.
typedef BrainStatus = ({bool thinking, List<LoginCard> logins});

/// Read again when an answer is stored; that one is being written comes by
/// itself.
final brainStatusProvider = NotifierProvider.autoDispose<BrainStatusNotifier, BrainStatus>(BrainStatusNotifier.new);

class BrainStatusNotifier extends Notifier<BrainStatus> {
  @override
  BrainStatus build() {
    final me = ref.watch(accountIdProvider);
    final reader = ref.keepRead(
      _read,
      LiveInterest(const {'direct'}, among: {me}),
      unheard: const Duration(seconds: 4),
    );
    ref.hear(LiveInterest(const {'answers'}, among: {me}), (e) {
      final thinking = e.writers.isNotEmpty;
      if (thinking == state.thinking) return;
      state = (thinking: thinking, logins: state.logins);
      reader.overtaken();
    });
    return (thinking: false, logins: const []);
  }

  Future<void> _read() async {
    try {
      final chat = await ref.read(tootiServiceProvider).dmListSelf();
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
                  child: CircularProgressIndicator(strokeWidth: 2, color: scheme.primary),
                ),
                SizedBox(width: context.space(10)),
                Text(context.l10n.decillionAssistantIsThinking(Brand.shown), style: AppRow.subtitleStyle(context)),
              ],
            ),
          ),
        for (final login in logins)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(12, 6, 12, 6)),
            child: GlassSurface(
              child: Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: McpLoginCardView(key: ValueKey('login:${login.bot}'), card: login),
              ),
            ),
          ),
      ],
    );
  }
}
