import 'package:flutter/material.dart';

import '../../../design/widgets/row_parts.dart';
import 'platform_traits.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/widgets/page_metrics.dart';

/// A row for a messenger or one of its accounts, with the messenger's round
/// logo where other rows have an icon.
class NetworkTile extends StatelessWidget {
  const NetworkTile({
    super.key,
    required this.network,
    required this.title,
    this.subtitle,
    this.state = '',
    this.alert = false,
    this.trailing,
    this.onTap,
    this.dimmed = false,
  });

  final String network;
  final String title;
  final String? subtitle;

  /// How it stands ("Connected"), before [subtitle] and in the accent colour.
  final String state;

  /// [state] needs the person: it is red.
  final bool alert;
  final Widget? trailing;
  final VoidCallback? onTap;

  /// Not available: drawn quieter and not tappable.
  final bool dimmed;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final line = subtitle ?? '';
    return Opacity(
      opacity: dimmed ? .5 : 1,
      child: AppRow(
        leading: PlatformBadge(platform: network, size: context.metrics.avatar),
        title: title,
        subtitle: line.isEmpty && state.isEmpty
            ? null
            : Text.rich(
                TextSpan(
                  children: [
                    if (state.isNotEmpty)
                      TextSpan(
                        text: state,
                        style: TextStyle(color: alert ? p.danger : p.accentText),
                      ),
                    if (state.isNotEmpty && line.isNotEmpty)
                      const TextSpan(text: ' · '),
                    TextSpan(text: line),
                  ],
                ),
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: AppRow.subtitleStyle(context),
              ),
        end: trailing,
        onTap: dimmed ? null : onTap,
      ),
    );
  }
}
