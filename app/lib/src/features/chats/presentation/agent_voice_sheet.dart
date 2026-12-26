import 'package:flutter/material.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../domain/models/bot.dart';
import '../../../shared/widgets/bot_avatar.dart';
import '../../../shared/pet/decillion_look.dart';
import '../../../shared/pet/pet.dart';
import '../../voice/live/live_voice_controller.dart';
import '../../voice/live/live_voice_model.dart';
import '../../../design/widgets/app_fab.dart';

class VoiceFab extends StatelessWidget {
  const VoiceFab({
    required this.active,
    required this.onPressed,
    this.mini = false,
  });

  final bool active;
  final VoidCallback onPressed;

  /// The desk's size and shape (40, round, as the switch beside it), in the
  /// desk's row.
  final bool mini;

  @override
  Widget build(BuildContext context) => SkyFab(
        // The desk keeps its copy mounted under Chat: one hero tag each.
        heroTag: mini ? 'agent-voice-fab-desk' : 'agent-voice-fab',
        mini: mini,
        // In the desk's row it is round, like the switch beside it.
        circle: mini,
        tooltip: active ? context.l10n.endVoiceCall : context.l10n.voiceCall,
        onPressed: onPressed,
        danger: active,
        icon: active ? AppIcons.phoneOff : AppIcons.audioLines,
      );
}

class AgentVoiceSheet extends StatelessWidget {
  const AgentVoiceSheet({
    required this.title,
    required this.voice,
    this.isBuddy = false,
    this.peerAvatar = '',
  });

  final String title;
  final LiveVoiceController voice;

  /// The personal assistant: Decillion's own creature.
  final bool isBuddy;

  /// The agent's avatar (its creature's look, or a picture's id).
  final String peerAvatar;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListenableBuilder(
      listenable: voice,
      builder: (context, _) {
        final state = voice.state;
        final failed = state == LiveState.error || voice.setupNeeded;
        return Material(
          type: MaterialType.transparency,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
              child: Column(
                children: [
                  Row(
                    children: [
                      const Spacer(),
                      IconButton(
                        tooltip: context.l10n.close,
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(AppIcons.close, size: 20),
                      ),
                    ],
                  ),
                  if (isBuddy)
                    DecillionPet(
                      size: 108,
                      mood: state == LiveState.listening ? PetMood.asking : PetMood.idle,
                      interactive: true,
                    )
                  else
                    BotAvatar(
                      bot: Bot(
                        id: '',
                        ownerId: '',
                        accountId: '',
                        name: title,
                        kind: 'agent',
                        vmType: '',
                        status: '',
                        avatar: peerAvatar,
                      ),
                      radius: 54,
                      ring: false,
                      mood: state == LiveState.listening ? PetMood.asking : PetMood.idle,
                    ),
                  const SizedBox(height: 14),
                  Text(
                    title,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    liveCaptions[state] ?? '',
                    style: TextStyle(color: scheme.onSurfaceVariant),
                  ),
                  if (voice.notice.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    Text(
                      voice.notice,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: failed ? scheme.error : scheme.onSurfaceVariant,
                        fontSize: AppText.label,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (voice.heard.isNotEmpty)
                            Text(appL10n.youColonText(voice.heard),
                                style: const TextStyle(fontSize: AppText.body)),
                          if (voice.said.isNotEmpty) ...[
                            const SizedBox(height: 10),
                            Text('$title: ${voice.said}',
                                style: const TextStyle(
                                    fontSize: AppText.body,
                                    fontWeight: FontWeight.w600)),
                          ],
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      FilledButton.tonalIcon(
                        onPressed:
                            state == LiveState.starting ? null : voice.tap,
                        icon: Icon(switch (state) {
                          LiveState.listening => AppIcons.check,
                          LiveState.thinking ||
                          LiveState.speaking =>
                            AppIcons.squareFilled,
                          _ => AppIcons.audioLines,
                        }),
                        label: Text(switch (state) {
                          LiveState.listening => context.l10n.done,
                          LiveState.thinking ||
                          LiveState.speaking =>
                            context.l10n.interrupt,
                          _ => context.l10n.talk,
                        }),
                      ),
                      const Spacer(),
                      FilledButton.icon(
                        onPressed: () => Navigator.of(context).maybePop(),
                        icon: const Icon(AppIcons.phoneOff),
                        label: Text(context.l10n.end),
                        style: FilledButton.styleFrom(
                          backgroundColor: ThemeChrome.glassFill(
                            context,
                            scheme.error,
                            ink: scheme.onError,
                          ),
                          foregroundColor: scheme.onError,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
