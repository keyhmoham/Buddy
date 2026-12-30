part of '../chat_page.dart';

/// What the person does with the chat, and how it went.
mixin _ChatPageConversation on _ChatPageBase {
  Future<void> _send(String body, List<String> mentions, List<String> attachments, {String replyTo = ''}) async {
    try {
      await _does.send(body, mentions, attachments, replyTo: replyTo);
    } catch (e) {
      if (mounted) say(context.l10n.sendFailed(errorText(e)));
      rethrow;
    }
  }

  Future<void> _change(Future<void> Function() change) async {
    try {
      await change();
    } catch (e) {
      say(appL10n.couldNotChangeIt(errorText(e)));
      rethrow;
    }
  }

  @override
  Future<void> _togglePin() async {
    final pin = !chat.pinned;
    try {
      await _does.pin(pin);
      if (!mounted) return;
      say(pin ? context.l10n.pinnedToTheTopOfYour : context.l10n.unpinned);
    } catch (e) {
      say(context.l10n.couldNotPin(errorText(e)));
    }
  }

  @override
  Future<void> _clear() async {
    final ok = await askFirst(
      context,
      title: context.l10n.deleteThisChat,
      text: chat.saved
          ? context.l10n.yourNotesWithTheDecillionAssistant(Brand.shown)
          : context.l10n.itIsDeletedForYouOnly(chat.title),
      action: context.l10n.delete2,
      danger: true,
    );
    if (!ok) return;
    try {
      await _does.clear();
      if (mounted && !widget.embedded) {
        await Navigator.of(context).maybePop();
      }
    } catch (e) {
      say(appL10n.couldNotDeleteTheChat(errorText(e)));
    }
  }

  @override
  Future<void> _toggleBlock() async {
    final block = !chat.blocked;
    if (block) {
      final ok = await askFirst(
        context,
        title: context.l10n.block(chat.title),
        text: context.l10n.neitherOfYouCanWriteIn,
        action: context.l10n.block2,
        danger: true,
      );
      if (!ok) return;
    }
    try {
      await _does.block(block);
    } catch (e) {
      say(appL10n.couldNot(block ? 'block' : 'unblock', errorText(e)));
    }
  }
}
