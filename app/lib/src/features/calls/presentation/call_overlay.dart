import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../core/utils/deferred_loader.dart';
import '../../../design/customization/theme_ui_spec.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../shared/theme_slots/theme_slot_host.dart';
import '../../../shared/widgets/avatar.dart';
import 'call.dart';
import 'call_page.dart' deferred as call_page;

/// The call screen, loaded when a call is first answered.
final _callPage = DeferredLoader(() => call_page.loadLibrary());

/// Loads the screen an answered call opens.
Future<void> loadIncomingCallScreen() async => _callPage.ensure();

/// Shows who calls, with a way to answer or not, over whatever is on the
/// screen.
class CallOverlay extends ConsumerWidget {
  const CallOverlay({super.key, required this.child});
  final Widget child;

  Future<void> _accept(BuildContext context, WidgetRef ref) async {
    try {
      final call = await ref.read(incomingCallProvider.notifier).accept();
      await _callPage.ensure();
      if (call != null && context.mounted) await call_page.CallPage.open(context, call, incoming: true);
    } catch (e) {
      if (context.mounted) {
        context.showMessage(context.l10n.couldNotAnswer(e));
      }
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final ringing = ref.watch(incomingCallProvider);
    final video = ringing?.video ?? false;
    final scheme = Theme.of(context).colorScheme;
    return Stack(
      fit: StackFit.expand,
      children: [
        child,
        if (ringing != null)
          Positioned(
            left: 12,
            right: 12,
            top: MediaQuery.paddingOf(context).top + 8,
            child: ThemeSlotHost(
              slot: ThemeChromeSlots.callOverlay,
              child: Material(
                elevation: 6,
                shape: context.style.shapeOf(context.corners(16)),
                color: context.surfaceColor(SurfaceRole.overlay),
                child: Padding(
                  padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 12, 10, 12)),
                  child: Row(
                    children: [
                      AppAvatar(ringing.peerName, size: 40),
                      SizedBox(width: context.space(12)),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(ringing.peerName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                    fontWeight: context.weight(700), fontSize: context.text.body)),
                            Text(
                              video
                                  ? context.l10n.incomingVideoCall
                                  : context.l10n.incomingVoiceCall,
                              style: TextStyle(
                                  fontSize: context.text.small,
                                  color: scheme.onSurfaceVariant),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        tooltip: context.l10n.decline,
                        onPressed: ref.read(incomingCallProvider.notifier).decline,
                        style: IconButton.styleFrom(
                          backgroundColor: scheme.errorContainer,
                          foregroundColor: scheme.onErrorContainer,
                        ),
                        icon: const Icon(AppIcons.phoneOff),
                      ),
                      SizedBox(width: context.space(6)),
                      IconButton(
                        tooltip: context.l10n.accept,
                        onPressed: () => _accept(context, ref),
                        style: IconButton.styleFrom(
                          backgroundColor: AppColors.successOf(context),
                          foregroundColor: scheme.onPrimary,
                        ),
                        icon: Icon(video
                            ? AppIcons.video
                            : AppIcons.phone),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
