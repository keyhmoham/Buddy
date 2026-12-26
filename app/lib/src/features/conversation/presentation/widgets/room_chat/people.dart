part of '../room_chat.dart';

/// Who wrote a message, and what a tap on their face opens.
mixin _RoomChatPeople on _RoomChatBase {
  /// The picture of [m]'s sender: as the node sent it with the message, else
  /// the agent's own when it is one of the room's.
  @override
  String _avatarOf(RoomMessage m) {
    if (m.senderAvatar.isNotEmpty) return m.senderAvatar;
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId)
        return b.avatar;
    }
    return '';
  }

  /// Prefs key for an agent sender: bot record id when known.
  @override
  String _agentPrefsId(RoomMessage m) {
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId) {
        return b.id.isNotEmpty ? b.id : b.accountId;
      }
    }
    return m.senderId;
  }

  /// What a tap on a face does: what the host says, or in Decillion's own chats the profile of who wrote.
  void Function(RoomMessage m)? get _avatarTap {
    final deps = widget.dependencies;
    // A host that brings its own message actions has other people than Decillion's in its chat.
    if (widget.onAvatarTap != null || widget.actions != null || deps == null) return widget.onAvatarTap;
    return (m) {
      final agent = _agentBotOf(m);
      unawaited(agent != null
          ? AppRoutes.current.openEntityProfile(context, deps, section: 'Agents', title: agent.name, id: agent.id)
          : AppRoutes.current.openAccountProfile(context, deps, accountId: m.senderId, handle: _senderOf(m).name));
    };
  }

  @override
  Widget _tappableFace(RoomMessage m, Widget face) {
    final tap = _avatarTap;
    // An agent that is not among the room's own has no profile to open.
    final known = _senderOf(m).agent ? (_agentBotOf(m)?.id ?? '') : m.senderId;
    if (tap == null || (widget.onAvatarTap == null && known.isEmpty)) return face;
    return GestureDetector(
      key: ValueKey('avatar-${m.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => tap(m),
      child: face,
    );
  }

  @override
  Bot? _agentBotOf(RoomMessage m) {
    for (final b in widget.mentionable) {
      if ((m.agentId.isNotEmpty &&
              (b.id == m.agentId || b.accountId == m.agentId)) ||
          b.id == m.senderId ||
          b.accountId == m.senderId)
        return b;
    }
    return null;
  }

  /// Whether [m] was written by the signed-in user. Assistant/agent replies
  /// can carry the user's own account id, so they never count as mine.
  @override
  bool _isMine(RoomMessage m) {
    if (m.senderId != widget.me) return false;
    if (m.senderIsAgent) return false;
    return !_senderOf(m).agent;
  }

  @override
  ({String name, bool agent}) _senderOf(RoomMessage m) {
    if (m.agentId.isNotEmpty) {
      for (final b in widget.mentionable) {
        if (b.id == m.agentId || b.accountId == m.agentId) {
          return (name: b.name, agent: true);
        }
      }
      return (
        name: m.senderName.isNotEmpty && m.senderId != widget.me
            ? m.senderName
            : appL10n.data('Decillion assistant'),
        agent: true,
      );
    }
    var sender = _sender(m.senderId);
    if (m.senderName.isNotEmpty &&
        !widget.memberNames.containsKey(m.senderId) &&
        !widget.mentionable.any(
          (b) => b.id == m.senderId || b.accountId == m.senderId,
        )) {
      sender = (name: m.senderName, agent: m.senderIsAgent);
    }
    return sender;
  }

  // Resolves a sender id to a display name: the agents in the workspace are
  // known by name, other members fall back to a short id.
  ({String name, bool agent}) _sender(String id) {
    for (final b in widget.mentionable) {
      if (b.id == id || b.accountId == id) {
        return (name: b.name, agent: true);
      }
    }
    final known = widget.memberNames[id];
    if (known != null && known.isNotEmpty) return (name: known, agent: false);
    if (id.isEmpty) return (name: appL10n.data('Unknown'), agent: false);
    return (
      name: id.length > 8 ? 'Member ${id.substring(id.length - 4)}' : id,
      agent: false,
    );
  }
}
