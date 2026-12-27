import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../domain/models/mcp_directory.dart';
import 'mcp_connect_dialog.dart';
import 'mcp_directory_view.dart';
import 'mcp_sign_in.dart';
import 'oauth_window.dart';
import '../../../../data/providers.dart';

/// The login card: an app the person needs asks them to sign in, in the chat
/// (an agent added it, an agent called it, or the personal chat needs it). It
/// carries no credential. "Sign in" opens the app's own provider page; an app
/// that takes a key asks for it in a dialog; and once the person is connected
/// the card says so, wherever it is read again.
class McpLoginCardView extends ConsumerStatefulWidget {
  const McpLoginCardView({
    super.key,
    required this.card,
    this.sign,
  });
  final LoginCard card;

  /// Replaces the sign-in flow (tests).
  final McpSignIn? sign;

  @override
  ConsumerState<McpLoginCardView> createState() => _McpLoginCardViewState();
}

class _McpLoginCardViewState extends ConsumerState<McpLoginCardView> {
  LoginCardState _state = LoginCardState.loading;
  bool _busy = false;
  String? _problem;

  McpSignIn get _sign => widget.sign ?? McpSignIn(ref.read(buddyServiceProvider));

  @override
  void initState() {
    super.initState();
    unawaited(_read());
  }

  /// Whether the person is signed in is the node's to say.
  Future<void> _read() async {
    try {
      final c = await ref.read(buddyServiceProvider)
          .toolConnection(widget.card.bot, widget.card.space);
      if (!mounted) return;
      setState(() => _state = loginCardState(
          loading: false,
          failed: false,
          auth: c.auth,
          connected: c.connected));
    } catch (_) {
      if (mounted) {
        setState(() => _state = loginCardState(loading: false, failed: true));
      }
    }
  }

  /// Runs inside the tap: on the web the sign-in window has to open before
  /// anything is awaited.
  Future<void> _signIn({bool reconnect = false}) async {
    final window = OAuthWindow.open();
    setState(() {
      _busy = true;
      _problem = null;
    });
    final card = widget.card;
    try {
      final out = await _sign.connect(context,
          botId: card.bot,
          spaceId: card.space,
          reconnect: reconnect,
          window: window);
      if (!mounted) return;
      if (out.needsToken) {
        await connectMcpTool(context,
            botId: card.bot,
            spaceId: card.space,
            name: card.name,
            credential: out.credential.isEmpty
                ? card.credential
                : out.credential,
            startWithKey: true);
      }
    } on McpNeedsClient {
      if (!mounted) return;
      // The provider registers no clients: the dialog asks for one.
      await connectMcpTool(context,
          botId: card.bot,
          spaceId: card.space,
          name: card.name,
          reconnect: reconnect);
    } catch (e) {
      if (mounted) setState(() => _problem = mcpSignInMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    unawaited(_read());
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = widget.card;
    final connected = _state == LoginCardState.connected;
    final open = _state == LoginCardState.open;
    final title = connected
        ? context.l10n.signedInTo(card.name)
        : open
            ? context.l10n.needsNoSignIn(card.name)
            : context.l10n.signInTo2(card.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(children: [
          Icon(connected ? AppIcons.circleCheck : AppIcons.logIn,
              size: context.iconSize(18), color: scheme.primary),
          SizedBox(width: context.space(8)),
          Expanded(
              child: Text(title,
                  style: TextStyle(fontWeight: context.weight(700)))),
        ]),
        if (card.reason.isNotEmpty && !connected) ...[
          SizedBox(height: context.space(4)),
          Text(card.reason),
        ],
        SizedBox(height: context.space(8)),
        if (_state == LoginCardState.loading)
          const SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(strokeWidth: 2))
        else if (connected)
          Row(children: [
            Text(context.l10n.connected,
                style: TextStyle(
                    fontWeight: context.weight(700), color: scheme.primary)),
            SizedBox(width: context.space(12)),
            InkWell(
              onTap: _busy ? null : () => _signIn(reconnect: true),
              child: Text(context.l10n.useAnotherAccount,
                  style: TextStyle(
                      fontSize: context.text.small,
                      color: scheme.primary,
                      decoration: TextDecoration.underline)),
            ),
          ])
        else if (!open) ...[
          Text(
              context.l10n.youSignInAtSOwn(card.name),
              style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant)),
          SizedBox(height: context.space(8)),
          Wrap(spacing: context.space(12), crossAxisAlignment: WrapCrossAlignment.center, children: [
            FilledButton.icon(
              onPressed: _busy ? null : () => _signIn(),
              icon: _busy
                  ? const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(AppIcons.logIn, size: context.iconSize(18)),
              label: Text(_busy ? context.l10n.waitingForSignIn : context.l10n.signIn),
            ),
            if (card.glamaUrl.isNotEmpty)
              ExternalLink(url: card.glamaUrl, label: context.l10n.viewOnGlama),
          ]),
        ],
        if (_problem != null) ...[
          SizedBox(height: context.space(6)),
          Text(_problem!, style: TextStyle(color: scheme.error, fontSize: context.text.small)),
        ],
      ],
    );
  }
}
