import 'package:flutter/foundation.dart';
import '../l10n/l10n.dart';

/// Local description of this install, stamped onto the session row
/// (`auth.session_update`).
Map<String, dynamic> thisDeviceMeta() {
  final platform = defaultTargetPlatform;
  final label = kIsWeb
      ? appL10n.webBrowser
      : switch (platform) {
          TargetPlatform.iOS => 'iPhone',
          TargetPlatform.android => appL10n.android,
          TargetPlatform.macOS => appL10n.mac,
          TargetPlatform.windows => appL10n.windows,
          TargetPlatform.linux => appL10n.linux,
          _ => appL10n.thisDevice,
        };
  return {
    'label': label,
    'platform': kIsWeb
        ? 'web'
        : switch (platform) {
            TargetPlatform.iOS => 'ios',
            TargetPlatform.android => 'android',
            TargetPlatform.macOS => 'macos',
            TargetPlatform.windows => 'windows',
            TargetPlatform.linux => 'linux',
            _ => 'unknown',
          },
  };
}
