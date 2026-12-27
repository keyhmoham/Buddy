import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../domain/direct_call.dart';
import 'call.dart';
import '../../../design/widgets/corner_clip.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../data/providers.dart';

/// A call on the whole screen: ringing, talking, ended.
class CallPage extends ConsumerWidget {
  const CallPage({super.key, required this.call, this.incoming = false});

  /// The call as it was started or answered.
  final DirectCall call;

  /// The other side called.
  final bool incoming;

  static Future<void> open(BuildContext context, DirectCall call, {bool incoming = false}) =>
      Navigator.of(context, rootNavigator: true).push(
        MaterialPageRoute<void>(
          fullscreenDialog: true,
          builder: (_) => CallPage(call: call, incoming: incoming),
        ),
      );

  static String _statusOf(BuildContext context, OpenCall open, {required bool media}) => switch (open.call.phase) {
    CallPhase.ended =>
      open.call.endReason.isEmpty ? context.l10n.callEnded : context.l10n.callEnded2(open.call.endReason),
    CallPhase.ringing => context.l10n.calling,
    CallPhase.active when !media => context.l10n.connectedSignalingOnlyOnThisPlatform,
    CallPhase.active => switch (open.media) {
      CallMedia.none || CallMedia.connecting =>
        context.l10n.data(open.call.video ? 'Video connecting…' : 'Voice connecting…'),
      CallMedia.connected => context.l10n.data(open.call.video ? 'Video connected' : 'Voice connected'),
      CallMedia.unavailable => context.l10n.mediaUnavailable(open.trouble),
      CallMedia.offerFailed =>
        inlineText(context, 'Offer failed: ${open.trouble}', 'تماس برقرار نشد: ${open.trouble}'),
      CallMedia.signalFailed => inlineText(context, 'Signal error: ${open.trouble}', 'خطای تماس: ${open.trouble}'),
    },
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = callProvider((call: call, incoming: incoming));
    final open = ref.watch(provider), does = ref.watch(provider.notifier);
    final media = ref.watch(callMediaProvider) != null;
    final scheme = Theme.of(context).colorScheme;
    final ended = open.call.phase == CallPhase.ended, talking = media && open.call.phase == CallPhase.active;
    final status = _statusOf(context, open, media: media);
    final remote = open.session?.remoteView, local = open.session?.localView;
    Future<void> hangUp() async {
      try {
        await does.hangUp();
      } catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      }
      if (context.mounted) await Navigator.of(context).maybePop();
    }


    return Scaffold(
      backgroundColor: context.surfaceColor(SurfaceRole.page),
      body: SafeArea(
        child: Column(
          children: [
            Align(
              alignment: AlignmentDirectional.topEnd,
              child: IconButton(
                tooltip: context.l10n.close,
                onPressed: ended
                    ? () => Navigator.of(context).maybePop()
                    : hangUp,
                icon: const Icon(AppIcons.close),
              ),
            ),
            Expanded(
              child: call.video && talking
                  ? Stack(
                      fit: StackFit.expand,
                      children: [
                        Positioned.fill(
                          child: remote ??
                              ColoredBox(
                                color: context.surfaceColor(SurfaceRole.inset),
                                child: Center(
                                  child: Text(status,
                                      style: TextStyle(
                                          color: scheme.onSurfaceVariant)),
                                ),
                              ),
                        ),
                        if (local != null)
                          PositionedDirectional(
                            end: 16,
                            bottom: 16,
                            width: 112,
                            height: 160,
                            child: CornerClip(
                              corners: context.corners(12),
                              child: ColoredBox(
                                color: Colors.black87,
                                child: local,
                              ),
                            ),
                          ),
                      ],
                    )
                  : Column(
                      children: [
                        const Spacer(),
                        AppAvatar(call.peerName, size: 96),
                        SizedBox(height: context.space(20)),
                        Text(call.peerName,
                            style: TextStyle(
                                fontSize: context.text.title, fontWeight: context.weight(700))),
                        SizedBox(height: context.space(8)),
                        Text(status,
                            style: TextStyle(
                                color: scheme.onSurfaceVariant)),
                        if (!media) ...[
                          SizedBox(height: context.space(12)),
                          Text(context.l10n.mediaRunsOnTheMobileDesktop,
                              style: TextStyle(
                                  fontSize: context.text.small,
                                  color: scheme.onSurfaceVariant)),
                        ],
                        const Spacer(),
                      ],
                    ),
            ),
            if (talking)
              Padding(
                padding: context.insets(const EdgeInsets.only(bottom: 12)),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    _RoundAction(
                      color: open.muted
                          ? scheme.secondary
                          : context.surfaceColor(SurfaceRole.inset),
                      icon: open.muted
                          ? AppIcons.micOff
                          : AppIcons.mic,
                      label: open.muted ? context.l10n.unmute : context.l10n.mute,
                      onPressed: () => does.mute(!open.muted),
                    ),
                    if (call.video) ...[
                      SizedBox(width: context.space(24)),
                      _RoundAction(
                        color: open.cameraOff
                            ? scheme.secondary
                            : context.surfaceColor(SurfaceRole.inset),
                        icon: open.cameraOff
                            ? AppIcons.videoOff
                            : AppIcons.video,
                        label: open.cameraOff ? context.l10n.camera : context.l10n.cameraOff,
                        onPressed: () => does.cameraOff(!open.cameraOff),
                      ),
                    ],
                  ],
                ),
              ),
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(24, 0, 24, 36)),
              child: ended
                  ? FilledButton(
                      onPressed: () => Navigator.of(context).maybePop(),
                      child: Text(context.l10n.done))
                  : _RoundAction(
                      color: scheme.error,
                      icon: AppIcons.phoneOff,
                      label: context.l10n.end,
                      onPressed: hangUp,
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RoundAction extends StatelessWidget {
  const _RoundAction({
    required this.color,
    required this.icon,
    required this.label,
    this.onPressed,
  });
  final Color color;
  final IconData icon;
  final String label;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) {
    final on = ThemeData.estimateBrightnessForColor(color) == Brightness.dark
        ? Colors.white
        : Colors.black87;
    return Column(
      children: [
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: color,
            foregroundColor: on,
            shape: const CircleBorder(),
            padding: context.insets(const EdgeInsets.all(18)),
          ),
          onPressed: onPressed,
          child: Icon(icon, size: context.iconSize(28)),
        ),
        SizedBox(height: context.space(8)),
        Text(label, style: TextStyle(fontWeight: context.weight(600))),
      ],
    );
  }
}

/// Calls [peerId] and shows the call.
Future<void> startDirectCall(
  BuildContext context, {
  required String peerId,
  required String peerLabel,
  bool video = false,
}) async {
  try {
    final call = DirectCall.read(await context.read(buddyServiceProvider).callStart(peerId, video: video));
    if (call != null && context.mounted) await CallPage.open(context, call.calling(peerLabel));
  } catch (e) {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.callFailed(e))));
    }
  }
}
