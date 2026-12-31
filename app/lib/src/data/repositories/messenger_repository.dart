import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../../core/live/wanted.dart';
import '../../domain/models/gateway_exception.dart';
import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_group.dart';
import '../../domain/models/messenger_login.dart';
import '../../domain/models/messenger_message.dart';
import '../../domain/models/reaction_choices.dart';
import '../services/messenger_api.dart';

part 'messenger_repository/chat_list.dart';
part 'messenger_repository/conversation.dart';
part 'messenger_repository/deleting.dart';
part 'messenger_repository/live.dart';
part 'messenger_repository/sending.dart';
part 'messenger_repository/state.dart';

/// What the repository needs of the messenger plugins to sync chats when one is loaded. A plugin
/// host implements it; the repository never imports the host.
abstract interface class ChatSyncPlugins {
  /// Notifies when plugins finish loading (or load again).
  Listenable get changes;

  /// Starts loading the plugins (safe to call repeatedly).
  Future<void> ensureLoaded();

  /// Whether a loaded plugin draws messages of [network].
  bool loadedFor(String network);
}

/// A chat opened from a search without being in the chat list.
class Visit {
  const Visit(this.chat, {this.join, this.onLeft});
  final BridgedChat chat;

  /// Joins the chat and answers its id among the person's chats (empty: none yet); null when they are already in it.
  final Future<String> Function()? join;

  /// Told when the chat's page closed and the chat is not one of the person's.
  final VoidCallback? onLeft;
}

/// The person's chats on other networks.
class MessengerRepository extends _MessengerBase
    with _MessengerChatList, _MessengerConversation, _MessengerSending, _MessengerDeleting, _MessengerLive {
  MessengerRepository(super.api, {super.syncEvery, super.syncTries, super.typingTimeout, super.onRead});

  /// Forgets everything held for the account that was signed in (sign-out, or another account): the chats, their
  /// messages and the networks. Screens still open read the empty state and the next account's first read fills it.
  void reset() {
    chats = _known = const [];
    for (final wanted in [_pins, _mutes, _reads, _timers]) {
      wanted.clear();
    }
    _heard.clear();
    _gone.clear();
    platforms = const [];
    devicePlatforms = const [];
    error = null;
    available = null;
    syncState.clear();
    _messages.clear();
    _echoes.clear();
    _overlays.clear();
    _older.clear();
    _typing.clear();
    _bots.clear();
    _botAsked.clear();
    _clearTypingTimers();
    _atStart.clear();
    _opened.clear();
    _openErrors.clear();
    _visited.clear();
    _synced.clear();
    _watching = null;
    _chatsFresh = false;
    _platformsAt = null;
    _notify();
  }

  /// Asks whether there is a gateway and, if so, loads the chats, finds the connected networks
  /// (each is read into the chat list) and starts the plugins.
  Future<void> init() async {
    // The chats of the last run show at once (offline cache) while the node is asked.
    unawaited(_showCachedChats());
    available = await api.available();
    notifyListeners();
    if (available != true) return;
    unawaited(_plugins?.ensureLoaded());
    unawaited(refreshPlatforms());
    // The live feed starts with its own snapshot of the chats, so it is asked for now, beside the first read of the list,
    // not after it (it used to wait for the whole list before the first event could arrive).
    if (_liveUsers > 0) startLive();
    await refreshChats();
  }

  @override
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    _clearTypingTimers();
    _plugins?.changes.removeListener(_pluginsChanged);
    stopLive();
    super.dispose();
  }
}

class _Overlay {
  _Overlay(this.id, this.edit);
  final String id;
  final BridgedMessage Function(BridgedMessage) edit;

  /// Null while the network has not answered; then the time after which the node's own copy is trusted again.
  DateTime? until;
}

class _Echo {
  _Echo(this.message);
  BridgedMessage message;
  String? confirmedId;
}

/// That a chat is read, asked of the network: the messages that arrive before it answers stay unread.
class _Read {
  int since = 0;

  int leaves(BridgedChat c) => min(c.unread, since);
}
