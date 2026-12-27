part of '../bridged_room_page.dart';

/// Buttons and menus of the network's bots.
mixin _BridgedRoomPageBots on _BridgedRoomPageBase {
  /// What the person does with a button under a message or a key of a bot's keyboard.
  Future<void> _pressButton(BridgedMessage m, BridgedButton b) async {
    final chat = _chat;
    if (chat == null || _pressing.isNotEmpty) return;
    switch (b.kind) {
      case 'url':
        final u = Uri.tryParse(b.url);
        if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
          await _openUrl(u);
        } else {
          say(context.l10n.couldNotOpenThatLink);
        }
      case 'copy':
        await Clipboard.setData(ClipboardData(text: b.url));
        say(appL10n.copied);
      case 'text':
        try {
          await widget.repo.send(chat.id, b.text);
        } catch (e) {
          say(_errorText(e));
        }
      case 'callback' || 'webapp':
        setState(() => _pressing = b.id);
        try {
          final r = await widget.repo.pressButton(chat.id, m.id, b.id);
          await _showPressResult(r);
        } catch (e) {
          say(_errorText(e));
        } finally {
          if (mounted) setState(() => _pressing = '');
        }
      default:
        say(context.l10n.buttonNotAvailable);
    }
  }

  Future<void> _showPressResult(ButtonResult r) async {
    if (!mounted) return;
    final u = r.url.isEmpty ? null : Uri.tryParse(r.url);
    if (u != null && (u.scheme == 'https' || u.scheme == 'http')) {
      // A mini app opens inside the app, with Telegram's Web Apps bridge; a plain link in the browser.
      if (r.webApp) {
        await showMiniApp(context, title: _chat?.title ?? '', signedUrl: r.url, full: r.full, openExternal: _openUrl);
      } else {
        await _openUrl(u);
      }
    }
    if (r.text.isEmpty || !mounted) return;
    if (r.alert) {
      await showDialog<void>(
        context: context,
        builder: (c) => AlertDialog(
          content: Text(r.text),
          actions: [TextButton(onPressed: () => Navigator.pop(c), child: Text(context.l10n.close))],
        ),
      );
    } else {
      say(r.text);
    }
  }

  /// Opens the bot's menu app.
  Future<void> _openBotMenu(BridgedChat chat) async {
    try {
      await _showPressResult(await widget.repo.pressButton(chat.id, '', 'menu'));
    } catch (e) {
      say(_errorText(e));
    }
  }

  @override
  Future<void> _openUrl(Uri u) async {
    // A link to a Telegram mini app opens it in the app, as Telegram does, and one to a chat or a person of a connected
    // messenger opens that; any other link, or one the network will not open, goes on to the browser.
    final chat = _chat;
    final app = chat != null && chat.platform == 'telegram' ? telegramMiniAppLink(u) : null;
    if (chat != null && app != null) {
      try {
        final r = await widget.repo.pressButton(chat.id, '', 'app:$app');
        if (r.webApp && r.url.isNotEmpty && mounted) {
          await showMiniApp(context, title: _miniAppTitle(u), signedUrl: r.url, openExternal: _openPlain);
          return;
        }
      } catch (_) {}
    }
    if (!mounted || await _openHere(u)) return;
    await _openPlain(u);
  }

  String _miniAppTitle(Uri u) => u.pathSegments.isEmpty ? '' : u.pathSegments.first;

  Future<void> _openPlain(Uri u) async {
    try {
      if (widget.openUrl != null) {
        await widget.openUrl!(u);
      } else {
        await launchUrl(u, mode: LaunchMode.externalApplication);
      }
    } catch (_) {
      say(appL10n.couldNotOpenThatLink);
    }
  }

  Widget? _keyboardBar(BridgedChat chat) {
    if (!chat.caps.replyKeyboard) return null;
    final k = widget.repo.keyboardOf(chat.id);
    if (k == null) return null;
    // A key of the keyboard answers the message that set it.
    BridgedMessage? owner;
    for (final m in widget.repo.messagesOf(chat.id).reversed) {
      if (m.keyboard != null) {
        owner = m;
        break;
      }
    }
    final from = owner;
    if (from == null) return null;
    return BotKeyboardPanel(
      // A keyboard set by another message opens again by itself.
      key: ValueKey('kb-${chat.id}-${from.id}'),
      keyboard: k,
      onKey: (b) => unawaited(_pressButton(from, b)),
    );
  }
}
