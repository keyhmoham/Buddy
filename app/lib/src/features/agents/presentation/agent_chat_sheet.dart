import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/theme_roles.dart';
import '../../../design/tokens/theme_surface.dart';
import '../../../domain/models/bot.dart';
import 'agent_status.dart';

/// Chat sheet for talking to an agent (message.ask).
class AgentChatSheet extends ConsumerStatefulWidget {
  const AgentChatSheet({super.key, required this.bot});
  final Bot bot;

  @override
  ConsumerState<AgentChatSheet> createState() => _AgentChatSheetState();
}

class _AgentChatSheetState extends ConsumerState<AgentChatSheet> {
  final controller = TextEditingController();
  final scroll = ScrollController();
  final List<Map<String, String>> _messages = [];
  bool _sending = false;

  @override
  void dispose() {
    controller.dispose();
    scroll.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    final text = controller.text.trim();
    if (text.isEmpty || _sending) return;
    // History is the prior turns (excluding the current message being sent);
    // otherwise the current prompt would be replayed twice to the model.
    final history = [
      for (final m in _messages)
        if (m['role'] == 'user' || m['role'] == 'agent')
          {'role': m['role'] == 'user' ? 'user' : 'assistant', 'content': m['body'] ?? ''},
    ];
    setState(() {
      _messages.add({'role': 'user', 'body': text});
      _sending = true;
    });
    controller.clear();
    try {
      final reply = await ref.read(buddyServiceProvider).askBot(widget.bot.id, text, history: history);
      if (!mounted) return;
      setState(() {
        _messages.add({'role': 'agent', 'body': reply});
        _sending = false;
      });
      _scrollToBottom();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _messages.add({'role': 'agent', 'body': inLanguage('Error: $e', 'خطا: $e')});
        _sending = false;
      });
    }
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (scroll.hasClients) {
        scroll.animateTo(scroll.position.maxScrollExtent, duration: context.motion(200), curve: Curves.easeOut);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final bot = widget.bot;
    final status = statusColor(context, bot.status);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: MediaQuery.sizeOf(context).height * 0.7,
          child: Column(
            children: [
              Padding(
                padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(16, 14, 8, 12)),
                child: Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: ShapeDecoration(
                        color: status.withValues(alpha: .14),
                        shape: context.style.shapeOf(
                          context.corners(12),
                          side: BorderSide(color: status.withValues(alpha: .28)),
                        ),
                      ),
                      child: Icon(AppIcons.bot, size: context.iconSize(20), color: status),
                    ),
                    SizedBox(width: context.space(12)),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            bot.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: context.text.lead,
                              letterSpacing: -.3,
                              fontWeight: context.weight(700),
                            ),
                          ),
                          SizedBox(height: context.space(2)),
                          Row(
                            children: [
                              if (bot.status == 'running') ...[
                                LiveDot(color: AppColors.successOf(context), size: 5),
                                SizedBox(width: context.space(5)),
                              ],
                              Text(
                                statusLabel(bot.status),
                                style: TextStyle(
                                  fontSize: context.text.small,
                                  fontWeight: context.weight(600),
                                  color: status,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    IconButton.filledTonal(
                      tooltip: context.l10n.close,
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(AppIcons.close),
                    ),
                  ],
                ),
              ),
              Divider(height: 1, color: scheme.outlineVariant.withValues(alpha: .5)),
              Expanded(
                child: _messages.isEmpty
                    ? Center(
                        child: Padding(
                          padding: context.insets(const EdgeInsets.symmetric(horizontal: 28)),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(AppIcons.messagesSquare, size: context.iconSize(36), color: scheme.onSurfaceVariant),
                              SizedBox(height: context.space(10)),
                              Text(
                                context.l10n.askAnything(bot.name),
                                textAlign: TextAlign.center,
                                style: TextStyle(color: scheme.onSurfaceVariant),
                              ),
                            ],
                          ),
                        ),
                      )
                    : ListView.builder(
                        controller: scroll,
                        padding: context.insets(const EdgeInsets.all(16)),
                        itemCount: _messages.length,
                        itemBuilder: (context, i) {
                          final m = _messages[i];
                          final isUser = m['role'] == 'user';
                          return Align(
                            alignment: isUser ? AlignmentDirectional.centerEnd : AlignmentDirectional.centerStart,
                            child: Container(
                              margin: context.insets(const EdgeInsets.only(bottom: 8)),
                              padding: context.insets(const EdgeInsets.symmetric(horizontal: 12, vertical: 8)),
                              constraints: const BoxConstraints(maxWidth: 320),
                              decoration: ShapeDecoration(
                                color: isUser
                                    ? ThemeRoles.bubbleFill(context)
                                    : context.surfaceColor(SurfaceRole.inset),
                                shape: context.style.shapeOf(context.corners(16)),
                              ),
                              child: Text(m['body'] ?? ''),
                            ),
                          );
                        },
                      ),
              ),
              if (_sending)
                Padding(
                  padding: context.insets(const EdgeInsets.all(8)),
                  child: const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
                ),
              Padding(
                padding: context.insets(const EdgeInsets.fromLTRB(12, 4, 12, 12)),
                child: Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: controller,
                        minLines: 1,
                        maxLines: 4,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _send(),
                        decoration: InputDecoration(hintText: context.l10n.message),
                      ),
                    ),
                    SizedBox(width: context.space(8)),
                    IconButton.filled(onPressed: _send, icon: const Icon(AppIcons.send)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
