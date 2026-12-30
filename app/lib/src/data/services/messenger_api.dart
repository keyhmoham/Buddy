import 'dart:typed_data';

import '../../domain/models/messenger.dart';
import '../../domain/models/messenger_find.dart';
import '../../domain/models/messenger_group.dart';
import '../../domain/models/messenger_login.dart';
import '../../domain/models/messenger_message.dart';
import '../../domain/models/reaction_choices.dart';
import '../../domain/models/receipt.dart';

/// What the app asks of the person's messengers (WhatsApp, Telegram, Signal, Discord, Slack, …).
///
/// Messengers are a feature of the Decillion node: its `messenger` action namespace connects the
/// accounts, reads their chats into one list, writes back to the networks and draws what each network
/// adds to a message with plugins that run on the node. The app is a thin client of it
/// (`NodeMessengerApi`); a fake stands in for it in tests.
abstract class MessengerApi {
  /// Whether this node has messengers switched on at all. Never throws: a node without them (or an
  /// unreachable one) simply has no messengers.
  Future<bool> available();

  Future<List<MessengerPlatform>> platforms();

  ///
  /// [local]: the network's client on this device (a plugin), not the node's bridge.
  Future<LoginStep> startLogin(String platform, String flow, {bool local = false});

  /// Answers a step. [paste] is for a cookies step: what the person pasted (a cURL
  /// command, a JSON object or a Cookie header); the node reads it.
  ///
  /// [browser] is a finished sign-in browser's session (see [browserStart]): the node takes
  /// what that browser found as this step's answer, so none of it passes through the app.
  Future<LoginStep> loginStep(
    String process,
    String stepId,
    String type,
    Map<String, dynamic> data, {
    String paste = '',
    String browser = '',
  });

  /// Opens a browser on the node for the cookies (or token) step a login process is on. The
  /// person signs in in a live window of it; the node reads the cookies itself. Where a web
  /// page cannot read another site's cookies (the web build), this is the way to sign in.
  Future<BrowserSession> browserStart(String process, {required int width, required int height});
  Future<void> cancelLogin(String process);
  Future<void> logout(String platform, String loginId);

  /// Lets agents answer when they are mentioned in the messenger's own app, or stops it.
  Future<void> setAgentsOutside(String platform, String loginId, {required bool on});

  /// Reads a connected network's chat list into the person's chats (and says whether more
  /// are still arriving). Never writes to a chat.
  Future<PlatformSync> syncPlatform(String platform);

  Future<List<BridgedChat>> chats();
  Future<HistoryPage> history(String chatId, {String before = '', int limit = 40});

  /// What the chat has shared (kind: all, media, gif, audio, voice, files, docs, links), newest first, a page at a time.
  Future<LibraryPage> library(String chatId, {String kind = 'all', String before = '', int limit = 60});
  Future<String> send(
    String chatId,
    String text, {
    String replyTo = '',
    String editOf = '',
    String txn = '',
    bool silent = false,
    int scheduleAt = 0,
  });
  Future<void> deleteMessage(String chatId, String eventId);
  Future<void> react(String chatId, String eventId, String key, {required bool on});

  /// Which emoji the chat takes as reactions right now.
  Future<ReactionChoices> reactionChoices(String chatId);
  Future<void> markRead(String chatId);

  /// Who has read a message the person wrote, in a chat whose network tells or can be asked.
  Future<MessageReaders> messageReaders(BridgedMessage message);

  /// Tells the chat the person is typing (or has stopped). Best effort: a network that shows no typing ignores it.
  Future<void> typing(String chatId, {required bool on});
  Future<BridgedChat> setAgentAccess(String chatId, bool allow);

  /// The person's own view of a chat: pin it or mute it. It never reaches the network. Null leaves a setting as it is.
  Future<void> setChatPrefs(String chatId, {bool? pinned, bool? muted});

  /// Clears a chat for the person only: the network empties it (or deletes the conversation from the person's side) where it
  /// can, otherwise the node hides what it held. The answer says which happened.
  Future<ChatClearResult> clearChat(String chatId);
  Future<String> startDm(String platform, String login, String identifier);

  /// Sends a file (a photo, a clip, a voice note) as a message. Returns the event id.
  Future<String> sendMedia(
    String chatId,
    Uint8List bytes, {
    required String name,
    required String mime,
    String caption = '',
    String replyTo = '',
    bool voice = false,
    int width = 0,
    int height = 0,
    int durationMs = 0,
    bool silent = false,
    int scheduleAt = 0,
    bool viewOnce = false,
    bool videoNote = false,
  });

  /// Starts a poll where the room's bridge takes them. Returns the event id.
  Future<String> startPoll(
    String chatId, {
    required String question,
    required List<String> answers,
    int maxSelections = 1,
    bool hidden = false,
  });

  /// Sets the person's vote on a poll (no answers takes it back).
  Future<void> vote(String chatId, String pollId, List<String> answers);

  /// One chat read on its own, with what only a single read has (a bot's commands). Null when the network cannot say.
  Future<BridgedChat?> chat(String chatId);

  /// Forwards messages to another chat of the same account.
  Future<void> forward(String chatId, List<String> messageIds, String toChatId, {bool hideAuthor = false});

  /// Forwards messages to several chats of any network or login: the network's own forward inside one account, a copy
  /// (text, files, places, contacts, polls as text, led by "Forwarded from") anywhere else. One result per target.
  Future<List<ForwardResult>> forwardMany(
    String chatId,
    List<String> messageIds,
    List<String> targets, {
    bool hideAuthor = false,
    String comment = '',
  });

  /// Keeps a file of a chat as a file of the person's own in Decillion (so it can go into a Decillion room) and returns its id.
  Future<String> keepMedia(String mediaUrl, {String chat = ''});
  Future<void> pinMessage(String chatId, String messageId, {required bool on});

  /// Starts a thread under a message; the thread is a chat of its own, and its id comes back.
  Future<String> startThread(String chatId, String messageId, String name);
  Future<void> star(String chatId, String messageId, {required bool on});

  /// Sets the chat's disappearing-message timer (0: off).
  Future<void> setDisappear(String chatId, int seconds);

  /// Sends a location ([kind] `location`: lat, lng, name) or a contact card (`contact`: name, phone).
  Future<String> sendRich(
    String chatId,
    String kind, {
    double lat = 0,
    double lng = 0,
    String name = '',
    String address = '',
    String phone = '',
    String replyTo = '',
    bool silent = false,
  });

  /// Presses a button of a message, or a bot's menu button (message empty, [button] `menu`).
  Future<ButtonResult> pressButton(String chatId, String messageId, String button);

  // ── plugins (they run on the node; a message arrives with what they drew) ──

  /// The messenger plugins the node runs and which networks they draw.
  Future<List<PluginInfo>> plugins();

  /// What a plugin does when the person taps something it drew: the node's `{actions: [...]}` answer, as it is.
  Future<Object?> pluginAction(String chatId, String messageId, String handler, Map<String, dynamic> data);

  /// The entries plugins add to a chat's attach menu: the node's list, as it is.
  Future<Object?> composerEntries(String chatId);

  // ── groups ──
  /// What groups [platform] can create (its bridge's own limits) and what it lets be changed.
  Future<GroupTypes> groupTypes(String platform);

  /// Who an identifier is on a network, to add them to a group.
  Future<PersonRef> resolvePerson(String platform, String login, String identifier);
  Future<List<PersonRef>> contacts(String platform, String login);
  Future<List<PersonRef>> searchPeople(String platform, String login, String query);

  /// Stores a picture for a group; returns its address (`mxc://`) to hand back.
  Future<String> uploadAvatar(Uint8List bytes, String mime);
  Future<NewGroup> createGroup({
    required String platform,
    required String login,
    required String type,
    required String name,
    String topic = '',
    String username = '',
    String avatarMxc = '',
    List<String> participants = const [],
    int disappearMs = 0,
  });
  Future<GroupDetails> group(String chatId);

  /// The profile of a chat (a person, group or channel), or of one [userId] seen in it (the id a message's sender carries).
  Future<BridgedProfile> profile(String chatId, {String userId = ''});
  Future<GroupOutcome> editGroup(String chatId, {String? name, String? topic, String avatarMxc = ''});
  Future<GroupOutcome> addMember(String chatId, String user);
  Future<GroupOutcome> removeMember(String chatId, String user);
  Future<GroupOutcome> setRole(String chatId, String user, {required bool admin});
  Future<GroupOutcome> leaveGroup(String chatId);

  // ── media ──

  /// Where the device reads a file or picture of a chat from: the node, with a short-lived token in
  /// the address, or the address a network on this device gave. Null when there is none (the caller
  /// shows initials): the node does not store a picture for every sender and member.
  String? mediaUrl(String relative, {String chat = ''});

  /// Live changes: a snapshot of the chats, then what happens in them. It ends with an error when the
  /// node cannot be reached.
  Stream<GatewayEvent> events();
}

/// Searching the person's messengers from Explore. Separate from [MessengerApi] so a fake of the API need not know of it.
/// One [find] is one kind of thing on one network: the app asks for each and fills its page as answers come.
abstract interface class MessengerFinder {
  /// [login] is empty for what needs no account. [check] asks only what is left of the allowance; [payStars] is the price
  /// the person agreed to for this one search.
  Future<FindPage> find(
    String platform,
    String login,
    String kind,
    String query, {
    String cursor = '',
    int limit = 20,
    String media = '',
    String sort = '',
    bool check = false,
    int payStars = 0,
  });

  /// Looks at a public chat without joining it. [target] is an answer's id or handle.
  Future<FoundPeek> peekFound(String platform, String login, String target);

  /// What the network shows of a person, a post with its answers, a feed, a list or a tag. [target] is an answer's id. [hitsOnly]
  /// asks just for another [tab], or for more of one ([cursor]).
  Future<FoundPage> foundPage(
    String platform,
    String login,
    String target, {
    String tab = '',
    String cursor = '',
    bool hitsOnly = false,
  });

  /// Likes, reposts or follows as the person, takes it back (not [on]), or deletes their own post. [act] is one of [FoundActs].
  Future<void> actOnFound(String platform, String login, String target, String act, {bool on = true});

  /// Answers a post in public as the person, or quotes it. The answer is the new post.
  Future<Found> replyToFound(String platform, String login, String target, String text, {bool quote = false});

  /// Writes to someone on a network that opens a chat only with a first message. The answer is the chat's id.
  Future<String> firstMessage(String platform, String login, String target, String text);

  /// Joins it. The answer is the chat's id, empty when the network has none for this app to open.
  Future<String> joinFound(String platform, String login, String target);

  /// The chat with a person or bot that was found.
  Future<String> startFound(String platform, String login, String target);

  /// The signed address of a bot's mini app.
  Future<ButtonResult> openFoundApp(String platform, String login, String target);

  /// Tells the network an answer it was paid to show was seen (`view`) or tapped (`click`).
  Future<void> sponsorEvent(String platform, String login, String ad, String event);

  /// The messages this device keeps that hold [query], newest first. Nothing leaves the device.
  Future<List<KeptMessage>> searchKept(String query, {int limit = 20});

  /// Drops what this device kept of a chat that was looked at and not joined.
  Future<void> forgetKept(String chatId);
}

/// Searching inside one chat. Separate from [MessengerApi] so a fake of the API need not know of it.
abstract interface class ChatSearcher {
  /// The messages of [chatId] that hold [query], newest first. Asked only when the person presses search.
  Future<ChatMatches> searchChat(String chatId, String query, {String cursor = ''});

  /// The members of a group whose names hold [query].
  Future<MemberPage> searchMembers(String chatId, String query, {String cursor = ''});
}

/// What an API can show of the chats before the node answers: the offline cache's copy (null: it holds none).
/// Separate from [MessengerApi] so a fake of the API need not know of it.
abstract interface class CachedMessengerReads {
  Future<List<BridgedChat>?> cachedChats();
  Future<HistoryPage?> cachedHistory(String chatId, {int limit = 40});
}
