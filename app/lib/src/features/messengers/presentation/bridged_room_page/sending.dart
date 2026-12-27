part of '../bridged_room_page.dart';

Future<(int, int)> _imageSize(Uint8List bytes) async {
  try {
    final codec = await ui.instantiateImageCodec(bytes);
    final frame = await codec.getNextFrame();
    final size = (frame.image.width, frame.image.height);
    frame.image.dispose();
    codec.dispose();
    return size;
  } catch (_) {
    return (0, 0);
  }
}

/// Sending.
mixin _BridgedRoomPageSending on _BridgedRoomPageBase {
  /// Scrolls to a message a search found. One too far back to scroll to is shown by itself.
  Future<void> _goTo(BridgedMessage m) async {
    final there = await widget.repo.loadUntil(widget.chatId, m);
    if (!mounted) return;
    if (there) {
      // The rows that were just read are laid out with the next frame.
      WidgetsBinding.instance.addPostFrameCallback((_) => _chrome.reveal?.call(m.id));
      WidgetsBinding.instance.scheduleFrame();
      return;
    }
    final note = inlineText(
      context,
      'This message is too far back to scroll to, or was deleted since.',
      'این پیام خیلی قدیمی‌تر از آن است که بتوان به آن رفت، یا پس از آن حذف شده است.',
    );
    final chat = _chat;
    if (chat == null || (m.body.isEmpty && m.media == null)) return say(note);
    await showAppSheet<void>(
      context,
      FoundPostSheet(
        found: FoundAt(
          FindSource(platform: chat.platform, name: _platformName, offers: const []),
          Found(kind: FindKinds.messages, id: m.id, title: chat.title, avatar: chat.avatar, message: m),
        ),
        api: widget.api,
        note: note,
        onLink: (_, u) {
          final link = Uri.tryParse(u);
          if (link != null) unawaited(_openUrl(link));
        },
      ),
    );
  }

  void _saveDraft() {
    if (_input.text.trim().isEmpty) {
      _drafts.remove(widget.chatId);
    } else {
      _drafts[widget.chatId] = _input.text;
    }
  }

  /// The Send button's long-press choices that this chat's network has.
  List<(IconData, String, String)> _sendMenu(BridgedChat chat) => [
    if (chat.caps.silent) (AppIcons.bellOff, context.l10n.sendSilently, 'silent'),
    if (chat.caps.schedule) (AppIcons.clockArrowUp, context.l10n.scheduleMessage, 'schedule'),
    if (chat.caps.viewOnce &&
        _actions.pending.values.any((f) => f.mime.startsWith('image/') || f.mime.startsWith('video/')))
      (AppIcons.filter, context.l10n.sendViewOnce, 'viewonce'),
    if (chat.caps.videoNote && _actions.pending.values.any((f) => f.mime.startsWith('video/')))
      (AppIcons.circleDot, context.l10n.sendRoundVideo, 'videonote'),
  ];

  Future<bool> _sendOption(String key) async {
    switch (key) {
      case 'silent':
        _silentNext = true;
      case 'viewonce':
        _viewOnceNext = true;
      case 'videonote':
        _videoNoteNext = true;
      case 'schedule':
        final at = await askScheduleTime(context);
        if (at == null) return false;
        _scheduleNext = at.millisecondsSinceEpoch;
      default:
        return false;
    }
    return true;
  }

  Future<void> _sendLocation() async {
    final chat = _chat;
    if (chat == null) return;
    final p = await pickLocation(context, asLink: chat.caps.locationAs.isNotEmpty);
    if (p == null) return;
    try {
      await widget.repo.sendRich(chat.id, 'location', lat: p.lat, lng: p.lng, name: p.name, address: p.address);
    } catch (e) {
      say(_errorText(e));
    }
  }

  Future<void> _sendContact() async {
    final chat = _chat;
    if (chat == null) return;
    final c = await pickContact(
      context,
      api: widget.api,
      platformId: chat.platform,
      platformName: _platformName,
      login: chat.loginId,
      how: chat.caps.contactAs,
    );
    if (c == null) return;
    try {
      await widget.repo.sendRich(chat.id, 'contact', name: c.name, phone: c.phone);
    } catch (e) {
      say(_errorText(e));
    }
  }

  Future<void> _setDisappear(BridgedChat chat) async {
    final s = await pickDisappear(context, chat.caps, chat.disappearAfter);
    if (s == null) return;
    try {
      await widget.repo.setDisappear(chat.id, s);
    } catch (e) {
      say(_errorText(e));
    }
  }

  Future<void> _send(String body, List<String> mentions, List<String> attachments, {String replyTo = ''}) async {
    final chat = _chat;
    if (chat == null) return;
    final files = [
      for (final id in attachments)
        if (_actions.pending[id] != null) _actions.pending[id]!,
    ];
    final silent = _silentNext, viewOnce = _viewOnceNext, videoNote = _videoNoteNext, at = _scheduleNext;
    _silentNext = _viewOnceNext = _videoNoteNext = false;
    _scheduleNext = 0;
    try {
      var reply = replyTo;
      var captioned = false;
      for (final f in files) {
        var w = 0, h = 0;
        if (f.mime.startsWith('image/')) (w, h) = await _imageSize(f.bytes!);
        final caption = files.length == 1 && chat.caps.caption && body.isNotEmpty;
        await widget.repo.sendMedia(
          chat.id,
          f.bytes!,
          name: f.name,
          mime: f.mime,
          caption: caption ? body : '',
          replyTo: reply,
          voice: f.voice,
          width: w,
          height: h,
          durationMs: f.durationMs,
          silent: silent,
          scheduleAt: at,
          viewOnce: viewOnce && f.mime.startsWith('image/') || viewOnce && f.mime.startsWith('video/'),
          videoNote: videoNote && f.mime.startsWith('video/'),
        );
        captioned = captioned || caption;
        reply = '';
        _actions.pending.remove(f.id);
      }
      if (body.isNotEmpty && !captioned) {
        await widget.repo.send(chat.id, body, replyTo: reply, silent: silent, scheduleAt: at);
      }
      if (at > 0 && mounted) {
        say(
          context.l10n.scheduledFor(
            '${MaterialLocalizations.of(context).formatShortDate(DateTime.fromMillisecondsSinceEpoch(at))} ${TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch(at)).format(context)}',
          ),
        );
      }
      _drafts.remove(widget.chatId);
    } catch (e) {
      say(_errorText(e));
      rethrow;
    }
  }

  Future<void> _edit(RoomMessage m, String body) async {
    try {
      await widget.repo.send(widget.chatId, body, editOf: m.id);
    } catch (e) {
      say(_errorText(e));
      rethrow;
    }
  }

  Future<void> _delete(RoomMessage m) async {
    try {
      await widget.repo.deleteMessage(widget.chatId, m.id);
    } catch (e) {
      say(_errorText(e));
    }
  }

  Future<void> _newPoll() async {
    final chat = _chat;
    if (chat == null) return;
    final draft = await showPollForm(context, chat.caps);
    if (draft == null || !mounted) return;
    try {
      await widget.repo.startPoll(
        chat.id,
        question: draft.question,
        answers: draft.answers,
        maxSelections: draft.multiple ? draft.answers.length : 1,
        hidden: draft.hidden,
      );
    } on GatewayException catch (e) {
      say(e.message);
    }
  }

  Future<void> _onPlugin(BridgedMessage m, String handler, Map<String, dynamic> data) async {
    final chat = _chat;
    final host = widget.plugins;
    if (chat == null || host == null) return;
    final actions = await host.act(handler, data, m, chat);
    for (final a in actions) {
      if (!mounted) return;
      await _run(a, m);
    }
  }

  Future<void> _run(PluginAction a, BridgedMessage? m) async {
    final chat = _chat;
    if (chat == null) return;
    try {
      switch (a) {
        case PluginVote(:final poll, :final answers):
          await widget.repo.vote(chat.id, poll, answers);
        case PluginOpenUrl(:final url):
          await _openUrl(url);
        case PluginCopy(:final text, :final toast):
          await Clipboard.setData(ClipboardData(text: text));
          say(toast.isEmpty ? appL10n.copied : toast);
        case PluginDialog():
          if (chat.caps.poll) await _newPoll();
        case PluginReact(:final message, :final key):
          final target = widget.repo.messagesOf(chat.id).where((x) => x.id == message).firstOrNull ?? m;
          if (target != null) await _actions.react(roomMessageOf(target), key);
      }
    } catch (e) {
      say(_errorText(e));
    }
  }

  Future<void> _sendAsMe(String text) async {
    try {
      await widget.repo.send(widget.chatId, text);
    } on GatewayException catch (e) {
      say(e.message);
    }
  }
}
