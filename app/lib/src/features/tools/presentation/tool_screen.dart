import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/page_app_bar.dart';
import '../../../design/widgets/status_tag.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/tool_models.dart';
import '../data/tools_api.dart';
import 'connect/mcp_connect_dialog.dart';
import 'tool_frontend_view.dart';
import '../../../data/providers.dart';

/// A tool opened full screen in a space: its frontend and what its backend is.
class ToolScreen extends ConsumerStatefulWidget {
  const ToolScreen({
    super.key,
    required this.bot,
    required this.spaceId,
    this.roomId = '',
  });
  final Bot bot;
  final String spaceId;
  final String roomId;

  @override
  ConsumerState<ToolScreen> createState() => _ToolScreenState();
}

class _ToolScreenState extends ConsumerState<ToolScreen> {
  late final ToolsApi _api = ToolsApi.of(ref.read(buddyServiceProvider));
  ToolInfo? _info;
  ToolFrontendPayload? _payload;

  /// Bumped to reload the frontend (e.g. after connecting an account).
  int _generations = 0;

  /// For a tool each person connects with their own account: whether the
  /// caller has connected it in this space (null until known).
  bool? _connected;

  String get _me =>
      ref.read(sessionProvider).session?.accountId ?? '';

  @override
  void initState() {
    super.initState();
    _api.get(widget.bot.id).then((info) {
      if (mounted) setState(() => _info = info);
      if (widget.spaceId.isNotEmpty) _checkConnection();
    }).catchError((Object _) {});
  }

  Future<void> _checkConnection() async {
    try {
      final state = await ref.read(buddyServiceProvider)
          .toolConnection(widget.bot.id, widget.spaceId);
      // Only an app each person connects to has a connection to show.
      if (mounted && personalApp(state.auth)) {
        setState(() => _connected = state.connected);
      }
    } catch (_) {}
  }

  Future<void> _connect() async {
    final ok = await connectMcpTool(context, ref.read(buddyServiceProvider),
        botId: widget.bot.id,
        spaceId: widget.spaceId,
        name: widget.bot.name,
        reconnect: _connected == true);
    if (ok && mounted) {
      setState(() {
        _connected = true;
        _generations++; // reload what the tool shows, now as the person
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = _info;
    return Scaffold(
      appBar: PageAppBar(
        title: Text(_payload?.title.isNotEmpty == true
            ? _payload!.title
            : widget.bot.name),
        actions: [
          if (info != null) ...[
            StatusTag(info.mode.label,
                Theme.of(context).colorScheme.primary),
            SizedBox(width: context.space(6)),
            if (info.hasFrontend)
              StatusTag(info.frontendMode.label,
                  Theme.of(context).colorScheme.tertiary),
          ],
          if (_connected != null)
            IconButton(
              tooltip: _connected!
                  ? context.l10n.reconnectYourAccount
                  : context.l10n.connectYourAccount,
              icon: Icon(
                  _connected! ? AppIcons.link : AppIcons.unlink),
              onPressed: _connect,
            ),
          SizedBox(width: context.space(8)),
        ],
      ),
      body: ToolFrontendView(
        key: ValueKey('${widget.bot.id}/$_generations'),
        api: _api,
        botId: widget.bot.id,
        spaceId: widget.spaceId,
        roomId: widget.roomId,
        userId: _me,
        onConnected: () {
          if (mounted) setState(() => _connected = true);
        },
        onLoaded: (p) {
          if (mounted) setState(() => _payload = p);
        },
      ),
    );
  }
}
