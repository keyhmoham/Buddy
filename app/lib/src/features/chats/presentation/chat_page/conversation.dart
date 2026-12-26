part of '../chat_page.dart';

/// Reads and sends the messages of the chat.
mixin _ChatPageConversation on _ChatPageBase {
  /// The conversation as the last visit left it (offline cache), shown before the node answers. It only
  /// fills an empty page: a live answer that arrived first, or messages already shown, are never replaced by it.
  Future<void> _showCached() async {
    try {
      final thread = _roomId;
      final kept = chat.direct
          ? await _service.fromCache(() => _service.fetchDirectChat(_peerId))
          : await _service.fromCache(() => _service.fetchRoomChat(chat.spaceId, thread));
      if (!mounted || !_initialLoading || thread != _roomId) return;
      setState(() {
        _page = kept;
        _initialLoading = false;
      });
    } catch (_) {
      // Nothing cached (or the cache is off): the chat waits for the node as before.
    }
  }

  Future<void> _load() async {
    if (_loading) {
      _reloadAfter = true;
      return;
    }
    _loading = true;
    var switched = false;
    try {
      final thread = _roomId;
      final res = chat.direct
          ? await _service.fetchDirectChat(_peerId)
          : await _service.fetchRoomChat(chat.spaceId, thread);
      if (!mounted) return;
      if (thread != _roomId) {
        switched = true;
        return;
      }
      final old = _page;
      final msgs = mergeNewestRoomMessages(old.messages, res.messages);
      final holdsOlder = msgs.length > res.messages.length;
      final hasMore = holdsOlder ? old.hasMore : res.hasMore;
      final changed = msgs.length != old.messages.length ||
          List.generate(msgs.length, (i) => i).any((i) =>
              i >= old.messages.length ||
              !old.messages[i].hasSameContentAs(msgs[i])) ||
          res.working != old.working ||
          res.workingDetail != old.workingDetail ||
          res.typing.join('\n') != old.typing.join('\n') ||
          res.peerSeenAt != old.peerSeenAt ||
          res.blocked != old.blocked ||
          res.canSend != old.canSend ||
          hasMore != old.hasMore;
      if (changed || _initialLoading) {
        setState(() {
          _page = res.copyWith(messages: msgs, hasMore: hasMore);
          _chat = _chat.copyWith(blocked: res.blocked, canSend: res.canSend);
          _initialLoading = false;
        });
      }
      _markSeen(msgs);
    } catch (_) {
      if (_initialLoading && mounted) {
        setState(() => _initialLoading = false);
      }
    } finally {
      _loading = false;
      final again = _reloadAfter;
      _reloadAfter = false;
      if ((switched || again) && mounted) unawaited(_load());
    }
  }

  Future<void> _loadOlder() async {
    if (_loadingOlder || !_page.hasMore || _page.messages.isEmpty) return;
    _loadingOlder = true;
    setState(() {});
    try {
      final oldest = _page.messages.first;
      final thread = _roomId;
      final res = chat.direct
          ? await _service.fetchDirectChat(_peerId, before: oldest.createdAt)
          : await _service.fetchRoomChat(chat.spaceId, thread,
              before: oldest.createdAt);
      if (!mounted || thread != _roomId) return;
      setState(() {
        _page = _page.copyWith(
          messages: mergeOlderRoomMessages(_page.messages, res.messages),
          hasMore: res.hasMore,
        );
      });
    } catch (_) {
    } finally {
      _loadingOlder = false;
      if (mounted) setState(() {});
    }
  }

  void _markSeen(List<RoomMessage> msgs) {
    if (msgs.isEmpty) return;
    final newest =
        msgs.map((m) => m.createdAt).reduce((a, b) => a.isAfter(b) ? a : b);
    if (_seen != null && !newest.isAfter(_seen!)) return;
    _seen = newest;
    if (chat.direct) {
      unawaited(_service.markDirectRead(_peerId).catchError((_) {}));
    } else {
      unawaited(_service.markSeen(chat.spaceId, newest).catchError((_) {}));
    }
  }

  Future<void> _send(
      String body, List<String> mentions, List<String> attachments,
      {String replyTo = ''}) async {
    try {
      if (chat.direct) {
        final others = _otherMentionedAgentIds(mentions, body);
        final assistant = _mentionsAssistant(body, mentions);
        final peer = chat.peer;
        final agentPeer = peer != null && peer.isAgent && !chat.saved;

        if (agentPeer && chat.spaceId.isNotEmpty) {
          // Person↔agent Direct on its space room. Backend directMentions:
          //   • no other agents named → founding peer agent runs
          //   • other agents @mentioned → those run (peer need not be named)
          // Replies are stored as users.directs (visible in dm_list).
          final List<String> address;
          if (others.isEmpty && !assistant) {
            address = const []; // bare → peer
          } else if (others.isNotEmpty) {
            address = others;
          } else {
            // Only @decillion: do not auto-run the peer.
            final aid = _assistantBotId;
            address = aid.isEmpty ? const [] : [aid];
          }
          final sent = await _service.sendRoomMessage(
            chat.spaceId,
            chat.roomId,
            body,
            mentions: address,
            attachments: attachments,
            replyTo: replyTo,
          );
          // Person↔person assistant path; also fine after a Direct store.
          if (assistant &&
              others.isEmpty &&
              sent.id.isNotEmpty &&
              address.isEmpty) {
            unawaited(_service.dmAgentAsk(sent.id).catchError((_) {}));
          }
        } else {
          // Person↔person, or agent DM before Direct space is bound.
          // users.dm_send asks the peer agent when `to` is an agent account.
          final sent = await _service.sendDirectMessage(_peerId, body,
              attachments: attachments, replyTo: replyTo);
          if (!chat.saved && assistant && sent.id.isNotEmpty) {
            unawaited(_service.dmAgentAsk(sent.id).catchError((_) {}));
          }
        }
      } else {
        // Project rooms: mentioned agents only; empty mentions → none.
        await _service.sendRoomMessage(chat.spaceId, _roomId, body,
            mentions: mentions, attachments: attachments, replyTo: replyTo);
      }
      _fastUntil = DateTime.now().add(const Duration(seconds: 30));
      await _load();
    } catch (e) {
      _say(context.l10n.sendFailed(e));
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
      await _load();
    } catch (e) {
      _say(context.l10n.couldNotChangeIt(e));
      rethrow;
    }
  }

  void _typing() => unawaited(
      _service.setTyping(chat.spaceId, _roomId, true).catchError((_) {}));

  void _switchThread(RoomThread thread) {
    final next = thread.isMain || thread.id == chat.roomId ? null : thread;
    if (next?.id == _thread?.id) return;
    setState(() {
      _thread = next;
      _page = const RoomChatPage();
      _initialLoading = true;
    });
    unawaited(_load());
  }

  @override
  Future<void> _togglePin() async {
    final pin = !chat.pinned;
    try {
      await _service.pinChat(_peerId, pin);
      if (!mounted) return;
      setState(() => _chat = pin
          ? _chat.copyWith(pinnedAt: DateTime.now())
          : _chat.copyWith(clearPin: true));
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
              child: Text(context.l10n.cancel)),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(context.l10n.delete2)),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _service.clearChat(_peerId);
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
          content: Text(
              context.l10n.neitherOfYouCanWriteIn),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(context.l10n.cancel)),
            FilledButton(
                onPressed: () => Navigator.pop(context, true),
                child: Text(context.l10n.block2)),
          ],
        ),
      );
      if (ok != true) return;
    }
    try {
      await _service.blockDirect(_peerId, block);
      if (!mounted) return;
      setState(() => _chat = _chat.copyWith(blocked: block));
      await _load();
    } catch (e) {
      _say(context.l10n.couldNot(block ? 'block' : 'unblock', e));
    }
  }
}
