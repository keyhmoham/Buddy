import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/capitalized.dart';
import '../../../design/customization/app_style.dart';
import '../../../design/theme/style_context.dart';
import 'platform_traits.dart';

/// The small badge on a chat's avatar that says which messenger it is on. It sits
/// in a ring of the card's colour so it reads on any theme and any avatar.
class NetworkMark extends StatelessWidget {
  const NetworkMark({super.key, required this.network, this.size = 15});
  final String network;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: _nameOf(network),
      child: Container(
        padding: context.insets(const EdgeInsets.all(2)),
        decoration: BoxDecoration(color: context.palette.card, shape: BoxShape.circle),
        child: PlatformBadge(platform: network, size: size),
      ),
    );
  }
}

/// One id per messenger. The on-device Messenger plugin calls itself `messenger`, the node's bridge
/// `facebook`: both are Facebook Messenger, so they share a badge, a colour and a filter.
String canonicalNetwork(String id) => id == 'messenger' ? 'facebook' : id;

/// The name people know a network by (for labels), from its id.
String _nameOf(String id) => switch (id) {
  'whatsapp' => 'WhatsApp',
  'telegram' => 'Telegram',
  'signal' => 'Signal',
  'facebook' => appL10n.messenger,
  'instagram' => 'Instagram',
  'gmessages' => 'Google Messages',
  'discord' => 'Discord',
  'slack' => 'Slack',
  'twitter' => 'X',
  'linkedin' => 'LinkedIn',
  'gvoice' => appL10n.googleVoice,
  'bluesky' => 'Bluesky',
  'zulip' => 'Zulip',
  'irc' => 'IRC',
  'bale' => 'Bale',
  'igap' => 'iGap',
  'rubika' => 'Rubika',
  'soroush' => 'Soroush Plus',
  'eitaa' => 'Eitaa',
  'basalam' => 'Basalam',
  'goftino' => 'Goftino',
  'gap' => 'Gap',
  'divar' => 'Divar',
  'claudeai' => 'Claude',
  'grokbot' => 'Grok Bot',
  'dots' => 'ChatGPT Dots',
  'duet' => 'Claude Duet',
  'muse' => 'Muse',
  _ => id.isEmpty ? appL10n.messenger : capitalized(id),
};

String networkName(String id) => _nameOf(canonicalNetwork(id));
