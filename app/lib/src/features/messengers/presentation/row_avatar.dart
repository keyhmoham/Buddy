import 'package:flutter/material.dart';

import '../../../core/network/cached_image.dart';
import '../../../design/theme/theme_chrome.dart';
import '../../../design/widgets/avatar_face.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/page_tiles.dart';
import '../../../shared/widgets/avatar.dart' show decodedAt;
import 'network_mark.dart';

/// The picture at the start of a row, with the badge of its messenger at the
/// corner. Without a picture it is the first letter of [name].
class RowAvatar extends StatelessWidget {
  const RowAvatar({
    super.key,
    required this.name,
    this.url,
    this.network = '',
    this.size,
  });
  final String name;
  final String? url;
  final String network;

  /// As large as the pictures of rows when null.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? context.metrics.avatar;
    return WithNetwork(
      network: network,
      size: size,
      child: AvatarFace(
        size: size,
        borderRadius: context.avatarBorderRadius(size),
        backgroundColor: Colors.transparent,
        foregroundImage: url == null
            ? null
            : decodedAt(
                context,
                cachedNetworkImage(url!, cacheWidth: (size * 3).round()),
                size,
              ),
        child: LetterTile(name, size: size),
      ),
    );
  }
}

/// [child], a picture [size] wide, with the badge of [network] over its corner.
class WithNetwork extends StatelessWidget {
  const WithNetwork({
    super.key,
    required this.network,
    required this.child,
    this.size,
  });
  final String network;
  final Widget child;

  /// As large as the pictures of rows when null.
  final double? size;

  @override
  Widget build(BuildContext context) {
    final size = this.size ?? context.metrics.avatar;
    return network.isEmpty
        ? child
        : SizedBox.square(
            dimension: size,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                child,
                PositionedDirectional(
                  end: -4,
                  bottom: -4,
                  child: NetworkMark(
                    network: network,
                    size: (size * .34).roundToDouble().clamp(15, 26),
                  ),
                ),
              ],
            ),
          );
  }
}
