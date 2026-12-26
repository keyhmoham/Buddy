import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/active_timer.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../domain/models/mcp_directory.dart';
import '../../../../shared/app_dependencies.dart';
import '../../../tools/presentation/connect/mcp_login_card.dart';

/// Compact brain UX for the personal Decillion assistant chat: the thinking line + sign-in cards.
class BrainStatusBar extends StatefulWidget {
  const BrainStatusBar({
    super.key,
    required this.dependencies,
    this.enabled = true,
  });

  final AppDependencies dependencies;
  final bool enabled;

  @override
  State<BrainStatusBar> createState() => _BrainStatusBarState();
}

class _BrainStatusBarState extends State<BrainStatusBar> {
  Timer? _poll;
  bool _thinking = false;
  // Apps the newest answer asks the person to sign in to (login cards).
  List<LoginCard> _logins = const [];

  @override
  void initState() {
    super.initState();
    if (widget.enabled) {
      _poll = ActiveTimer.periodic(const Duration(seconds: 4), (_) => _refresh());
      unawaited(_refresh());
    }
  }

  @override
  void didUpdateWidget(covariant BrainStatusBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.enabled && !oldWidget.enabled) {
      _poll ??=
          ActiveTimer.periodic(const Duration(seconds: 4), (_) => _refresh());
      unawaited(_refresh());
    }
    if (!widget.enabled && oldWidget.enabled) {
      _poll?.cancel();
      _poll = null;
      setState(() {
        _thinking = false;
      });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (!widget.enabled) return;
    try {
      final res = await widget.dependencies.service.dmListSelf();
      if (!mounted) return;
      final working = res['agents_working'];
      final thinking = working is List && working.isNotEmpty;
      final messages = res['messages'];
      var logins = const <LoginCard>[];
      if (messages is List) {
        for (final raw in messages) {
          if (raw is! Map) continue;
          final proposal = raw['proposal'];
          if (proposal is! Map) continue;
          // The newest answer's login cards stay until the person has signed in.
          final cards = loginCardsOf(proposal['cards']);
          if (cards.isNotEmpty) logins = cards;
        }
      }
      setState(() {
        _thinking = thinking;
        _logins = logins;
      });
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    if (!widget.enabled ||
        (!_thinking && _logins.isEmpty)) {
      return const SizedBox.shrink();
    }
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_thinking)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 4)),
            child: Row(
              children: [
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: scheme.primary,
                  ),
                ),
                SizedBox(width: context.space(10)),
                Text(context.l10n.decillionAssistantIsThinking,
                    style: TextStyle(
                        fontStyle: FontStyle.italic,
                        color: scheme.onSurfaceVariant)),
              ],
            ),
          ),
        for (final login in _logins)
          Card(
            margin: context.insets(const EdgeInsets.fromLTRB(12, 6, 12, 6)),
            child: Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(14, 12, 14, 12)),
              child: McpLoginCardView(
                key: ValueKey('login:${login.bot}'),
                service: widget.dependencies.service,
                card: login,
              ),
            ),
          ),
      ],
    );
  }
}
