import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../data/providers.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/page_tiles.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../../shared/links/external_link.dart';
import '../../data/tool_reads.dart';
import 'mcp_connect_form.dart';
import 'mcp_sign_in.dart';
import 'oauth_window.dart';

/// The login card: an app the person needs asks them to sign in, in the chat
/// (an agent added it, an agent called it, or the personal chat needs it). It
/// carries no credential. "Sign in" opens the app's own provider page; an app
/// that takes a key asks for it in a dialog; and once the person is connected
/// the card says so, wherever it is read again.
class McpLoginCardView extends ConsumerStatefulWidget {
  const McpLoginCardView({super.key, required this.card, this.sign});
  final LoginCard card;

  /// Replaces the sign-in flow (tests).
  final McpSignIn? sign;

  @override
  ConsumerState<McpLoginCardView> createState() => _McpLoginCardViewState();
}

class _McpLoginCardViewState extends ConsumerState<McpLoginCardView> {
  bool _busy = false;
  String? _problem;

  McpSignIn get _sign => widget.sign ?? McpSignIn(ref.read(tootiServiceProvider));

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
      final out = await _sign.connect(
        context,
        botId: card.bot,
        spaceId: card.space,
        reconnect: reconnect,
        window: window,
      );
      if (!mounted) return;
      if (out.needsToken) {
        await connectMcpTool(
          context,
          botId: card.bot,
          spaceId: card.space,
          name: card.name,
          credential: out.credential.isEmpty ? card.credential : out.credential,
          startWithKey: true,
        );
      }
    } on McpNeedsClient {
      if (!mounted) return;
      // The provider registers no clients: the dialog asks for one.
      await connectMcpTool(context, botId: card.bot, spaceId: card.space, name: card.name, reconnect: reconnect);
    } catch (e) {
      if (mounted) setState(() => _problem = mcpSignInMessage(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
    if (mounted) ref.invalidate(toolConnectionProvider((bot: card.bot, space: card.space)));
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final card = widget.card;
    final read = ref.watch(toolConnectionProvider((bot: card.bot, space: card.space)));
    final state = loginCardState(
      loading: read.isLoading && !read.hasValue,
      failed: read.hasError,
      auth: read.value?.auth,
      connected: read.value?.connected,
    );
    final connected = state == LoginCardState.connected;
    final open = state == LoginCardState.open;
    final title = connected
        ? context.l10n.signedInTo(card.name)
        : open
        ? context.l10n.needsNoSignIn(card.name)
        : context.l10n.signInTo2(card.name);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            IconTile(connected ? AppIcons.check : AppIcons.logIn, size: 36, iconSize: 18),
            SizedBox(width: context.space(12)),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: AppRow.titleStyle(context)),
                  if (connected)
                    Text(context.l10n.connected, style: AppRow.subtitleStyle(context))
                  else if (card.reason.isNotEmpty)
                    Text(card.reason, style: AppRow.subtitleStyle(context)),
                ],
              ),
            ),
            if (connected)
              RowButton(label: context.l10n.useAnotherAccount, busy: _busy, onPressed: () => _signIn(reconnect: true)),
          ],
        ),
        if (state == LoginCardState.loading) ...[
          SizedBox(height: context.space(12)),
          const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
        ] else if (!connected && !open) ...[
          SizedBox(height: context.space(12)),
          Text(context.l10n.youSignInAtSOwn(card.name), style: AppRow.subtitleStyle(context)),
          SizedBox(height: context.space(12)),
          Wrap(
            spacing: context.space(12),
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              FilledButton.icon(
                onPressed: _busy ? null : () => _signIn(),
                icon: _busy
                    ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                    : Icon(AppIcons.logIn, size: context.iconSize(18)),
                label: Text(_busy ? context.l10n.waitingForSignIn : context.l10n.signIn),
              ),
              if (card.glamaUrl.isNotEmpty) ExternalLink(url: card.glamaUrl, label: context.l10n.viewOnGlama),
            ],
          ),
        ],
        if (_problem != null) ...[
          SizedBox(height: context.space(6)),
          Text(
            _problem!,
            style: TextStyle(color: scheme.error, fontSize: context.text.small),
          ),
        ],
      ],
    );
  }
}
