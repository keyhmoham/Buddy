part of '../chat_page.dart';

/// What the person does with the chat, and how it went.
mixin _ChatPageConversation on _ChatPageBase {
  Future<void> _send(
    String body,
    List<String> mentions,
    List<String> attachments, {
    String replyTo = '',
  }) async {
    try {
      await _model.send(body, mentions, attachments, replyTo: replyTo);
    } catch (e) {
      if (mounted) _say(context.l10n.sendFailed(e));
      rethrow;
    }
  }

  void _say(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      _say(context.l10n.couldNotChangeIt(e));
      rethrow;
    }
  }

  @override
  Future<void> _togglePin() async {
    final pin = !chat.pinned;
    try {
      await _model.pin(pin);
      if (!mounted) return;
      _say(pin ? context.l10n.pinnedToTheTopOfYour : context.l10n.unpinned);
    } catch (e) {
      _say(context.l10n.couldNotPin(e));
    }
  }

  @override
  Future<void> _clear() async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(AppIcons.trash2),
        title: Text(context.l10n.deleteThisChat),
        content: Text(
          chat.saved
              ? context.l10n.yourNotesWithTheDecillionAssistant
              : context.l10n.itIsDeletedForYouOnly(chat.title),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(context.l10n.cancel),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(context.l10n.delete2),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _model.clear();
      if (mounted && !widget.embedded) {
        await Navigator.of(context).maybePop();
      }
    } catch (e) {
      _say(context.l10n.couldNotDeleteTheChat(e));
    }
  }

  @override
  Future<void> _toggleBlock() async {
    final block = !chat.blocked;
    if (block) {
      final ok = await showAppDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(AppIcons.blocked),
          title: Text(context.l10n.block(chat.title)),
          content: Text(context.l10n.neitherOfYouCanWriteIn),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(context.l10n.cancel),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.block2),
            ),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await _model.block(block);
    } catch (e) {
      _say(context.l10n.couldNot(block ? 'block' : 'unblock', e));
    }
  }
}
