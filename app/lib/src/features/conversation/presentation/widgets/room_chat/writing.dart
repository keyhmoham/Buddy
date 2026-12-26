part of '../room_chat.dart';

/// The message being written.
mixin _RoomChatWriting on _RoomChatBase {
  @override
  void _typed(String _) {
    // The send button turns into Stop on an empty composer, and a leading /
    // offers the prompt commands.
    setState(() {});
    final now = DateTime.now();
    if (widget.onTyping == null ||
        _editing != null ||
        now.difference(_typedAt) < const Duration(seconds: 4)) {
      return;
    }
    _typedAt = now;
    widget.onTyping!();
  }

  void _inputFocused() {
    // Tapping the text field brings up the phone's keyboard: the bot's one steps aside.
    if (_inputFocus.hasFocus && _kbOpen) setState(() => _kbOpen = false);
  }

  @override
  void _toggleBotKeyboard() {
    if (_kbOpen) {
      setState(() => _kbOpen = false);
      _inputFocus.requestFocus();
    } else {
      _inputFocus.unfocus();
      setState(() => _kbOpen = true);
    }
  }

  void _measureComposer() {
    final h = _composerKey.currentContext?.size?.height;
    if (h != null && (h - _composerH).abs() > 0.5 && mounted) setState(() => _composerH = h);
  }

  @override
  void _pickCommand(PromptCommand c) {
    if (widget.botCommands.contains(c)) {
      // A bot's command goes at once, like a tap on a suggestion in a messenger.
      unawaited(_submit(c.command));
      return;
    }
    final text = '${c.command} ';
    input.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
    setState(() {});
  }

  @override
  void _pickMention([BuildContext? anchor]) {
    final agents = widget.mentionable;
    if (agents.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.l10n.noAgentsInThisWorkspaceTo),
        ),
      );
      return;
    }
    showAppPicker<Bot>(
      context: context,
      anchor: anchor,
      showDragHandle: false,
      builder: (context) => SafeArea(
        child: SizedBox(
          height: 360,
          child: Column(
            children: [
              Padding(
                padding: context.insets(const EdgeInsets.all(16)),
                child: Text(
                  context.l10n.mentionAnAgent,
                  style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                ),
              ),
              Expanded(
                child: ListView.separated(
                  itemCount: agents.length,
                  separatorBuilder: (_, __) => const Divider(height: 1),
                  itemBuilder: (context, i) {
                    final b = agents[i];
                    final already = _mentions.contains(b.id);
                    return ListTile(
                      leading: BotAvatar(bot: b, radius: 14),
                      title: Text(b.name, style: TextStyle(fontSize: context.text.label)),
                      subtitle: Text(
                        b.kind,
                        style: TextStyle(fontSize: context.text.small),
                      ),
                      trailing: Icon(
                        already
                            ? AppIcons.circleCheck
                            : AppIcons.circlePlus,
                      ),
                      onTap: () => Navigator.pop(context, b),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    ).then((b) {
      if (b == null || !mounted) return;
      setState(() {
        _mentions.add(b.id);
        _mentionNames[b.id] = b.name;
        if (!input.text.endsWith(' ')) input.text += ' ';
        input.text += '@${b.name} ';
      });
    });
  }

  @override
  void _removeMention(String id) {
    setState(() => _mentions.remove(id));
  }

  // Opens the markup message designer (like the post designer) so the user can
  // author a rich message and send it to the room chat.
  @override
  Future<void> _openDesigner() async {
    final initial = input.text.trim().isEmpty ? null : input.text.trim();
    final md = await showMessageDesigner(context, initial: initial);
    if (md == null || md.trim().isEmpty || !mounted) return;
    final attachments = _drafts
        .where((d) => d.uploaded && d.fileId.isNotEmpty)
        .map((d) => d.fileId)
        .toList();
    input.text = md;
    try {
      await widget.onSend?.call(
        md,
        _mentions.toList(),
        attachments,
        replyTo: _replyTo?.id ?? '',
      );
    } catch (_) {
      // The parent reports the error. Keep the designed message and files.
      return;
    }
    if (!mounted) return;
    input.clear();
    setState(() {
      _mentions.clear();
      _replyTo = null;
      for (final d in _drafts.toList()) {
        _drafts.remove(d);
      }
    });
  }

  @override
  Future<void> _sendOptions() async {
    final key = await showAppPicker<String>(
      context: context,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          for (final (icon, label, value) in widget.sendMenu) ListTile(leading: Icon(icon), title: Text(label), onTap: () => Navigator.pop(context, value)),
          SizedBox(height: context.space(8)),
        ]),
      ),
    );
    if (key == null || !mounted) return;
    final go = await widget.onSendOption?.call(key) ?? false;
    if (go && mounted) await _submit(input.text);
  }

  @override
  Future<void> _submit(String value) async {
    final editing = _editing;
    if (editing != null) {
      final body = value.trim();
      if (body.isEmpty || _sending) return;
      setState(() => _sending = true);
      try {
        if (body != editing.body.trim()) {
          await widget.onEdit?.call(editing, body);
        }
        if (!mounted) return;
        input.clear();
        setState(() => _editing = null);
      } catch (_) {
        // The parent reports the error; keep the text to retry.
      } finally {
        if (mounted) setState(() => _sending = false);
      }
      return;
    }
    final drafts = _drafts
        .where((d) => d.uploaded && d.fileId.isNotEmpty)
        .toList();
    final attachments = drafts.map((d) => d.fileId).toList();
    if (value.trim().isEmpty && attachments.isEmpty) return;
    if (_sending) return;
    setState(() => _sending = true);
    try {
      await widget.onSend?.call(
        value.trim(),
        _mentions.toList(),
        attachments,
        replyTo: _replyTo?.id ?? '',
      );
      if (!mounted) return;
      // Success: drop the sent attachments and clear the composer.
      for (final d in _drafts.toList()) {
        _drafts.remove(d);
      }
      input.clear();
      setState(() {
        _mentions.clear();
        _replyTo = null;
      });
    } catch (_) {
      // Keep the composer + drafts so the user can retry.
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  /// Puts dictated text where the cursor is; the person sends it.
  @override
  void _dictated(String text) {
    final value = input.value;
    final at = value.selection.isValid
        ? value.selection.start
        : value.text.length;
    final end = value.selection.isValid
        ? value.selection.end
        : value.text.length;
    final before = value.text.substring(0, at);
    final spaced = before.isEmpty || before.endsWith(' ') ? text : ' $text';
    input.value = TextEditingValue(
      text: before + spaced + value.text.substring(end),
      selection: TextSelection.collapsed(offset: at + spaced.length),
    );
    _typed(input.text);
  }
}
