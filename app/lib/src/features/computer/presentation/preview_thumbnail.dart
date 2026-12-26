import 'package:flutter/material.dart';

import '../../../data/services/buddy_service.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../desk/presentation/web/web_page_frame.dart';
import '../../desk/presentation/web_page_view.dart';
import 'preview_states.dart';
import 'preview_view.dart';
import 'space_computer.dart';

/// A preview drawn as a small browser window: the page live (looked at,
/// not used) while the computer is awake, a dark screen while it sleeps.
class PreviewThumbnail extends StatelessWidget {
  const PreviewThumbnail({
    super.key,
    required this.service,
    required this.preview,
    required this.state,
  });

  final BuddyService service;
  final PublishedPreview preview;
  final ComputerState state;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final live = state == ComputerState.awake && webPageFrameSupported;
    Widget dot(Color c) => Container(
      width: 6,
      height: 6,
      margin: context.insetsDirectional(const EdgeInsetsDirectional.only(end: 4)),
      decoration: BoxDecoration(color: c, shape: BoxShape.circle),
    );
    return Container(
      decoration: context.surfaceDecoration(
        SurfaceRole.inset,
        borderRadius: AppShape.borderRadius(context, 12),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          // The window's bar.
          Container(
            height: 20,
            padding: context.insets(const EdgeInsets.symmetric(horizontal: 8)),
            color: context.surfaceColor(SurfaceRole.inset),
            child: Row(
              children: [
                dot(const Color(0xFFFF5F57)),
                dot(const Color(0xFFFEBC2E)),
                dot(const Color(0xFF28C840)),
                SizedBox(width: context.space(4)),
                Expanded(
                  child: Container(
                    height: 12,
                    padding: context.insets(const EdgeInsets.symmetric(horizontal: 6)),
                    alignment: AlignmentDirectional.centerStart,
                    decoration: BoxDecoration(
                      color: context.surfaceColor(SurfaceRole.insetSoft),
                      borderRadius: context.corners(6),
                    ),
                    child: Text(
                      ':${preview.port}',
                      style: TextStyle(
                        fontSize: context.text.small,
                        height: 1,
                        color: scheme.onSurfaceVariant,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          AspectRatio(
            aspectRatio: 16 / 10,
            child: live
                ? ColoredBox(
                    color: Colors.white,
                    child: WebPageView(
                      key: ValueKey('thumb-${preview.page}'),
                      service: service,
                      page: preview.page,
                      showStrip: false,
                      interactive: false,
                    ),
                  )
                : DarkPage(state: state),
          ),
        ],
      ),
    );
  }
}
