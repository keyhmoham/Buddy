import 'dart:typed_data';

import 'package:flutter/widgets.dart';

import '../../../data/services/tooti_service.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/reaction_choices.dart';
import '../../../domain/models/receipt.dart';
import '../../../domain/models/room_message.dart';
import '../../../domain/models/uploaded_file.dart';

/// What a chat does with a message beyond sending it: react, hide, keep its files, store an
/// upload, show an attachment. [RoomChat] asks this instead of calling the Decillion service,
/// so a conversation that does not live in a Decillion room (a connected messenger's chat)
/// can use the same screen with its own backend. A method a conversation cannot honour is
/// switched off by its `can…` getter, and the screen then does not offer it.
abstract class RoomChatActions {
  const RoomChatActions();

  /// Which reactions the picker offers. A Decillion room takes any single emoji.
  Future<ReactionChoices> reactionChoices() => Future.value(const ReactionChoices());

  bool get canReact => true;
  bool get canHide => true;
  bool get canKeep => true;
  bool get canDesign => true;

  /// Whether a reacted emoji is shown at once (the screen adds it itself) or only once the host's list carries it.
  bool get optimisticReactions => true;

  /// Whether [m] can be forwarded to another chat.
  bool canForwardMessage(RoomMessage m) => m.body.trim().isNotEmpty || m.attachments.isNotEmpty;

  /// The network's own version of messages about to be forwarded, when they are a messenger chat's; null for a Decillion chat.
  ForwardOrigin? forwardOrigin(List<RoomMessage> messages) => null;
  bool get canViewEditHistory => true;
  bool get canPickFolder => true;

  /// Whether files and voice notes can be added to a message.
  bool get canAttach => true;
  bool get canRecordVoice => true;

  /// Per-message permissions. Defaults follow what the screen was given callbacks for.
  bool canReplyTo(RoomMessage m) => true;
  bool canEdit(RoomMessage m) => true;

  /// Whether it can be asked who has read [m], which the person wrote; in a talk of two the ticks say it all.
  bool canAskReaders(RoomMessage m) => false;
  Future<MessageReaders> readersOf(RoomMessage m) async => const MessageReaders([], complete: false);

  /// The picture of someone in [readersOf]; null when their [MessageReader.avatar] is a stored file's id, or there is none.
  ImageProvider<Object>? pictureOf(MessageReader reader) => null;
  bool canDelete(RoomMessage m, {required bool mine, required bool moderator}) => mine || moderator;

  Future<void> react(RoomMessage m, String emoji);
  Future<void> hide(RoomMessage m);
  Future<void> keep(RoomMessage m);

  /// Stores a draft attachment until the message is sent; the returned file's id is what the
  /// screen hands to `onSend`.
  Future<UploadedFile> upload({
    required String name,
    required String mime,
    required Uint8List bytes,
    bool voice = false,
    int durationMs = 0,
    List<int> waveform = const [],
  });

  /// Drops an upload that was never sent.
  Future<void> discard(UploadedFile file);

  /// Whether a voice note is stored as a voice note (with its length and waveform) rather than a plain audio file.
  bool get storesVoice => true;

  // ── showing attachments ──

  Map<String, String> get mediaHeaders;
  String? mediaUrl(UploadedFile file);
  Future<Uint8List> mediaBytes(UploadedFile file);

  /// A sender's picture; null falls back to the screen's own (a Decillion file id).
  ImageProvider<Object>? avatarOf(RoomMessage m) => null;

  /// Entries a conversation adds to a message's menu (a network's forward, pin or star): icon, label and a key that
  /// [runMessageAction] gets back.
  List<(IconData, String, String)> extraMessageActions(RoomMessage m) => const [];
  Future<void> runMessageAction(BuildContext context, RoomMessage m, String key) async {}

  /// Opens a message's edit history; null when [canViewEditHistory] is false.
  Future<void> showEditHistory(BuildContext context, RoomMessage m) async {}
}

/// The Decillion service's own answer, for rooms and direct chats: the behaviour the screen had
/// before it asked an interface.
class ServiceChatActions extends RoomChatActions {
  const ServiceChatActions(
    this.service, {
    required this.direct,
    required this.spaceId,
    required this.roomId,
    required this.peerId,
  });

  final TootiService service;
  final bool direct;
  final String spaceId;
  final String roomId;
  final String peerId;

  bool get _dmUpload => direct && peerId.isNotEmpty;

  @override
  bool get canAttach => _dmUpload || spaceId.isNotEmpty;

  @override
  bool get canRecordVoice => _dmUpload || (!direct && spaceId.isNotEmpty);

  @override
  bool get storesVoice => true;

  @override
  Future<void> react(RoomMessage m, String emoji) =>
      direct ? service.dmReact(m.id, emoji: emoji) : service.messageReact(spaceId, m.id, emoji: emoji);

  @override
  bool canAskReaders(RoomMessage m) => !direct;

  @override
  Future<MessageReaders> readersOf(RoomMessage m) => service.fetchMessageReaders(m.id);

  @override
  Future<void> hide(RoomMessage m) => direct ? service.dmHide(m.id) : service.messageHide(spaceId, m.id);

  @override
  Future<void> keep(RoomMessage m) => direct ? service.dmKeep(m.id) : service.messageKeep(spaceId, m.id);

  @override
  Future<UploadedFile> upload({
    required String name,
    required String mime,
    required Uint8List bytes,
    bool voice = false,
    int durationMs = 0,
    List<int> waveform = const [],
  }) => _dmUpload
      ? service.dmFileUpload(
          peerId,
          name: name,
          mime: mime,
          bytes: bytes,
          voice: voice,
          durationMs: durationMs,
          waveform: waveform,
        )
      : service.uploadFile(
          spaceId,
          roomId: roomId,
          name: name,
          mime: mime,
          bytes: bytes,
          voice: voice,
          durationMs: durationMs,
          waveform: waveform,
        );

  @override
  Future<void> discard(UploadedFile file) async {
    await service.deleteFile(file.id);
  }

  @override
  Map<String, String> get mediaHeaders => service.authHeaders();

  @override
  String? mediaUrl(UploadedFile file) => service.fileContentUrl(file.id);

  @override
  Future<Uint8List> mediaBytes(UploadedFile file) => service.downloadFile(file.id);
}
