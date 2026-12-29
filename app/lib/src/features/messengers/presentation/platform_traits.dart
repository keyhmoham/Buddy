import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../domain/models/messenger_login.dart';
import '../../../shared/ui_kit/qr_encoder.dart';

/// How one network looks and is explained in the app. These are hardcoded on
/// purpose, one entry per network, because they are the app's own words and
/// colours. They are chosen **at runtime** by the id the gateway reports: a
/// network the gateway does not list never appears, and one this table does
/// not know still works, with [PlatformTraits.generic].
class PlatformTraits {
  const PlatformTraits({
    required this.color,
    required this.short,
    required this.connectHint,
    this.identifierKeyboard = TextInputType.text,
    this.picturesFirst = false,
  });

  final Color color;

  /// One or two letters for the badge.
  final String short;

  /// What to tell someone before they connect, in the network's own terms.
  final String connectHint;

  /// What the keyboard offers when typing who to message.
  final TextInputType identifierKeyboard;

  /// Its posts are pictures and videos with a few words, not words that may have a picture: they are drawn the picture
  /// first, and many of them stand as a grid.
  final bool picturesFirst;

  static const generic = PlatformTraits(
    color: Color(0xFF607D8B),
    short: '#',
    connectHint: 'Follow the steps to connect your account.',
  );

  static const _all = <String, PlatformTraits>{
    'whatsapp': PlatformTraits(
      color: Color(0xFF25D366),
      short: 'WA',
      connectHint:
          'Link this app as a device: scan a QR code in WhatsApp (Settings → Linked devices), or enter a pairing code on your phone.',
      identifierKeyboard: TextInputType.phone,
    ),
    'telegram': PlatformTraits(
      color: Color(0xFF229ED9),
      short: 'TG',
      connectHint:
          'Sign in with your phone number and the code Telegram sends you, or scan a QR code from the Telegram app.',
    ),
    'signal': PlatformTraits(
      color: Color(0xFF3A76F0),
      short: 'SG',
      connectHint: 'On your phone open Signal → Settings → Linked devices → +, then scan the code shown here.',
    ),
    'facebook': PlatformTraits(
      color: Color(0xFF0084FF),
      short: 'FB',
      connectHint:
          'Sign in to Messenger on a computer and paste the request here, or use your email and password with Messenger Lite.',
    ),
    'instagram': PlatformTraits(
      color: Color(0xFFE4405F),
      short: 'IG',
      connectHint: 'Sign in to Instagram on a computer and paste the request here.',
      picturesFirst: true,
    ),
    'gmessages': PlatformTraits(
      color: Color(0xFF1A73E8),
      short: 'GM',
      connectHint:
          'Sign in with your Google account on a computer and paste the request here, then tap the emoji shown on your phone.',
      identifierKeyboard: TextInputType.phone,
    ),
    'discord': PlatformTraits(
      color: Color(0xFF5865F2),
      short: 'DC',
      connectHint:
          'Paste your Discord user token. It gives full access to your account (and Discord\'s rules discourage using it), so treat it like a password.',
    ),
    'slack': PlatformTraits(
      color: Color(0xFF4A154B),
      short: 'SL',
      connectHint: 'Sign in with an email link, a token from your browser, or your Slack app tokens.',
    ),
    'twitter': PlatformTraits(
      color: Color(0xFF14171A),
      short: 'X',
      connectHint: 'Sign in to X on a computer and paste the request here, or use your password.',
    ),
    'linkedin': PlatformTraits(
      color: Color(0xFF0A66C2),
      short: 'in',
      connectHint: 'Sign in to LinkedIn on a computer and paste the request here, or use your password.',
    ),
    'gvoice': PlatformTraits(
      color: Color(0xFF34A853),
      short: 'GV',
      connectHint: 'You will sign in with your Google account.',
      identifierKeyboard: TextInputType.phone,
    ),
    'bluesky': PlatformTraits(
      color: Color(0xFF0085FF),
      short: 'BS',
      connectHint: 'Use your handle and an app password.',
    ),
    'claudeai': PlatformTraits(
      color: Color(0xFFD97757),
      short: 'CL',
      connectHint:
          'Sign in to claude.ai in the window that opens. Unofficial: Anthropic\'s terms may not allow this, and it only reaches your Claude chats.',
    ),
    // The AI assistants (ai_messengers.dart): not networks of their own, but badged like them.
    'grokbot': PlatformTraits(color: Color(0xFF16181C), short: 'GK', connectHint: 'Through Slack.'),
    'dots': PlatformTraits(color: Color(0xFF10A37F), short: 'DT', connectHint: 'Through Slack.'),
    'duet': PlatformTraits(color: Color(0xFFD97757), short: 'DU', connectHint: 'Through your claude.ai sign-in.'),
    'muse': PlatformTraits(color: Color(0xFF7C3AED), short: 'MU', connectHint: 'Through WhatsApp.'),
    'zulip': PlatformTraits(
      color: Color(0xFF6492FE),
      short: 'ZU',
      connectHint: 'Use your Zulip address and an API key.',
    ),
    'irc': PlatformTraits(color: Color(0xFF607D8B), short: 'IR', connectHint: 'Choose a network and a nickname.'),
    'bale': PlatformTraits(
      color: Color(0xFF00B2A9),
      short: 'BA',
      connectHint:
          'Use your phone number and the code, or a bot token. Unofficial: Bale may block accounts that use it.',
    ),
    'igap': PlatformTraits(
      color: Color(0xFFE53935),
      short: 'IG',
      connectHint: 'Use your phone number and the SMS code. Experimental: not yet tried against iGap\'s servers.',
    ),
    'rubika': PlatformTraits(
      color: Color(0xFFD81B60),
      short: 'RU',
      connectHint:
          'Use your phone number and the SMS code. Unofficial: Rubika may change this or block accounts that use it.',
    ),
    'soroush': PlatformTraits(
      color: Color(0xFF1E88E5),
      short: 'SP',
      connectHint:
          'Use your phone number and the code, or a bot token. Unofficial: Soroush Plus may block accounts that use it.',
    ),
    'eitaa': PlatformTraits(
      color: Color(0xFFF57C00),
      short: 'EI',
      connectHint:
          'Use your phone number and the code. Unofficial: Eitaa may change this or block accounts that use it.',
    ),
    'basalam': PlatformTraits(
      color: Color(0xFF00A693),
      short: 'BM',
      connectHint: 'Use an access token from Basalam\'s developer panel.',
    ),
    'goftino': PlatformTraits(
      color: Color(0xFF5C6BC0),
      short: 'GO',
      connectHint: 'Use your Goftino API key and an operator\'s email.',
    ),
    'gap': PlatformTraits(
      color: Color(0xFF26A69A),
      short: 'GP',
      connectHint: 'Use a bot token from Gap. Your own Gap chats cannot be connected.',
    ),
    'divar': PlatformTraits(
      color: Color(0xFFA62626),
      short: 'DV',
      connectHint: 'Allow access on Divar\'s own page. Shows the chats people start on your ads.',
    ),
    'imessage': PlatformTraits(color: Color(0xFF34C759), short: 'iM', connectHint: ''),
    'googlechat': PlatformTraits(color: Color(0xFF00AC47), short: 'GC', connectHint: ''),
  };

  static PlatformTraits of(String platformId) => _all[platformId == 'messenger' ? 'facebook' : platformId] ?? generic;

  /// The ids this table knows (a test checks it covers everything the gateway can list).
  static Iterable<String> get known => _all.keys;
}

/// A round badge for a network.
class PlatformBadge extends StatelessWidget {
  const PlatformBadge({super.key, required this.platform, this.size = 36});
  final String platform;
  final double size;

  @override
  Widget build(BuildContext context) {
    final t = PlatformTraits.of(platform);
    return Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: t.color, shape: BoxShape.circle),
      child: Text(
        t.short,
        style: TextStyle(color: Colors.white, fontWeight: context.weight(700), fontSize: size * .36),
      ),
    );
  }
}

/// A QR code, drawn from the repository's own encoder (no image from the server).
class QrView extends StatelessWidget {
  const QrView({super.key, required this.data, this.size = 220});
  final String data;
  final double size;

  @override
  Widget build(BuildContext context) {
    QrCode? qr;
    try {
      qr = data.isEmpty ? null : QrCode.encode(data, ecc: QrEcc.medium);
    } catch (_) {
      qr = null;
    }
    if (qr == null) {
      return SizedBox(
        width: size,
        height: size,
        child: const Center(child: CircularProgressIndicator()),
      );
    }
    return Semantics(
      label: context.l10n.qrCodeToScanWithYour,
      child: Container(
        padding: context.insets(const EdgeInsets.all(10)),
        color: Colors.white,
        child: CustomPaint(size: Size.square(size), painter: _QrPainter(qr)),
      ),
    );
  }
}

class _QrPainter extends CustomPainter {
  _QrPainter(this.qr);
  final QrCode qr;

  @override
  void paint(Canvas canvas, Size size) {
    final cell = size.width / qr.size;
    final ink = Paint()..color = Colors.black;
    for (var y = 0; y < qr.size; y++) {
      for (var x = 0; x < qr.size; x++) {
        if (qr.dark(x, y)) canvas.drawRect(Rect.fromLTWH(x * cell, y * cell, cell + .5, cell + .5), ink);
      }
    }
  }

  @override
  bool shouldRepaint(_QrPainter old) => old.qr != qr;
}

/// A short label for an account state.
String loginStateLabel(MessengerLogin l) => switch (l.state) {
  'CONNECTED' => appL10n.connected,
  'CONNECTING' => appL10n.connecting,
  'TRANSIENT_DISCONNECT' => appL10n.reconnecting,
  'BAD_CREDENTIALS' => appL10n.signInAgain,
  'LOGGED_OUT' => appL10n.signedOut,
  '' => appL10n.unknown,
  _ => l.state.toLowerCase().replaceAll('_', ' '),
};
