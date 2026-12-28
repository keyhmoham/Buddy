import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_tag.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/tool_models.dart';
import '../data/tool_reads.dart';
import 'connect/mcp_connect_form.dart';
import 'tool_frontend_view.dart';

/// A tool opened full screen in a space: its frontend and what its backend is.
class ToolScreen extends ConsumerStatefulWidget {
  const ToolScreen({super.key, required this.bot, required this.spaceId, this.roomId = ''});
  final Bot bot;
  final String spaceId;
  final String roomId;

  @override
  ConsumerState<ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends ConsumerState<ToolScreen> {
  ToolFrontendPayload? _payload;

  /// Bumped to reload the frontend (e.g. after connecting an account).
  int _generations = 0;

  void _askAgain() => ref.invalidate(toolConnectionProvider((bot: widget.bot.id, space: widget.spaceId)));

  Future<void> _connect(bool connected) async {
    final ok = await connectMcpTool(
      context,
      botId: widget.bot.id,
      spaceId: widget.spaceId,
      name: widget.bot.name,
      reconnect: connected,
    );
    if (ok && mounted) {
      _askAgain();
      setState(() => _generations++); // reload what the tool shows, now as the person
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = ref.watch(toolInfoProvider(widget.bot.id)).value;
    // Only an app each person connects to has a connection to show.
    final connected = widget.spaceId.isEmpty || info == null
        ? null
        : switch (ref.watch(toolConnectionProvider((bot: widget.bot.id, space: widget.spaceId))).value) {
            final account? when personalApp(account.auth) => account.connected,
            _ => null,
          };
    return Scaffold(
      appBar: PageAppBar(
        title: Text(_payload?.title.isNotEmpty == true ? _payload!.title : widget.bot.name),
        actions: [
          if (info != null) ...[
            AppTag(info.mode.label, color: Theme.of(context).colorScheme.primary),
            SizedBox(width: context.space(6)),
            if (info.hasFrontend) AppTag(info.frontendMode.label, color: Theme.of(context).colorScheme.tertiary),
          ],
          if (connected != null)
            IconButton(
              tooltip: connected ? context.l10n.reconnectYourAccount : context.l10n.connectYourAccount,
              icon: Icon(connected ? AppIcons.link : AppIcons.unlink),
              onPressed: () => _connect(connected),
            ),
          SizedBox(width: context.space(8)),
        ],
      ),
      body: ToolFrontendView(
        key: ValueKey('${widget.bot.id}/$_generations'),
        botId: widget.bot.id,
        spaceId: widget.spaceId,
        roomId: widget.roomId,
        onConnected: () {
          if (mounted) _askAgain();
        },
        onLoaded: (p) {
          if (mounted) setState(() => _payload = p);
        },
      ),
    );
  }
}
