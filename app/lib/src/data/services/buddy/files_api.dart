import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import '../../../core/cache/blob_cache.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/network/api_client.dart';
import '../../../domain/models/uploaded_file.dart';
import 'accounts_api.dart';
import 'buddy_api.dart';
import 'spaces_api.dart';

/// Files, attachments and avatars.
mixin FilesApi on BuddyApi, SpacesApi, AccountsApi {
  /// Build the absolute URL that streams a file's raw bytes for direct media
  /// preview/playback. On web, media elements (<img>/<video>/<audio>) cannot
  /// reliably set the Authorization header, so the session token is appended as
  /// a query parameter; everywhere else auth flows through [authHeaders].
  String fileContentUrl(String fileId) {
    final base = '${client.baseUrl}/v1/files/$fileId/content';
    if (kIsWeb) {
      final token = session?.token ?? '';
      if (token.isNotEmpty) {
        return '$base?token=${Uri.encodeQueryComponent(token)}';
      }
    }
    return base;
  }

  /// Turns a media address from post/message markup into a URL [Image.network]
  /// (and video/audio players) can load: a stored file id or `/v1/files/…`
  /// path becomes [fileContentUrl], a root-relative path is joined to the
  /// gateway, and http(s)/data URLs are left as they are.
  String resolveContentUrl(String ref) {
    ref = ref.trim();
    if (ref.isEmpty) return ref;
    final lower = ref.toLowerCase();
    if (lower.startsWith('http://') || lower.startsWith('https://') || lower.startsWith('data:')) {
      return ref;
    }
    final fileId = RegExp(
      r'^(?:(?:attachment|file):/?/?|/v1/files/)?([0-9a-fA-F]{32})(?:/content)?(?:\?.*)?$',
    ).firstMatch(ref)?.group(1);
    if (fileId != null && !RegExp(r'^0+$').hasMatch(fileId)) {
      return fileContentUrl(fileId);
    }
    if (ref.startsWith('/')) {
      final base = client.baseUrl.replaceFirst(RegExp(r'/$'), '');
      return '$base$ref';
    }
    return ref;
  }

  /// Build the absolute gateway URL for a sandbox proxy path (e.g.
  /// `/v1/proxy/{id}/`, or a platform's frontend `/v1/platforms/{slug}/app/`). The session token is appended as a query parameter so
  /// a webview (which cannot reliably set Authorization headers on every
  /// platform) can authenticate against the gateway.
  String proxyUrl(String proxyPath) {
    final p = proxyPath.startsWith('/') ? proxyPath : '/$proxyPath';
    final path = Uri.parse(p);
    if (path.hasScheme ||
        path.hasAuthority ||
        !RegExp(r'^/v1/(proxy/[0-9a-fA-F]{32}|platforms/[a-z][a-z0-9-]{1,47}/app)/').hasMatch(path.path) ||
        path.pathSegments.any((segment) => segment == '..' || segment == '.')) {
      throw FormatException(appL10n.invalidGatewayPreviewPath);
    }
    final base = Uri.parse('${client.baseUrl.replaceFirst(RegExp(r'/$'), '')}$p');
    final token = session?.token ?? '';
    return base
        .replace(
          queryParameters: {
            for (final entry in base.queryParameters.entries)
              if (entry.key != 'token') entry.key: entry.value,
            if (token.isNotEmpty) 'token': token,
          },
        )
        .toString();
  }

  /// Headers needed to fetch a raw content URL with the signed-in identity.
  Map<String, String> authHeaders() => {
    if (session?.token != null && session!.token.isNotEmpty) 'Authorization': 'Bearer ${session!.token}',
  };

  /// Stores a picture chosen as an avatar and returns its file id. It is
  /// stored public (`users.file_upload`): an avatar is shown to everyone who
  /// can see the account, workspace, agent or app it stands for.
  Future<String> uploadAvatar({required String name, required String mime, required Uint8List bytes}) async {
    final resp = await client.call(
      'users',
      'file_upload',
      body: {'name': name, 'mime': mime, 'data': base64Encode(bytes), 'public': true},
    );
    final id = '${(resp.body as Map?)?['file_id'] ?? ''}';
    if (id.isEmpty) {
      throw ApiException('UPLOAD_FAILED', appL10n.thePictureCouldNotBeStored);
    }
    return id;
  }

  /// Sets (a stored picture's id) or clears ("") the signed-in account's
  /// avatar (`auth.profile_update`).
  Future<void> setMyAvatar(String fileId) async {
    await client.call(
      'auth',
      'profile_update',
      body: {
        'profile': {'avatar': fileId},
      },
    );
  }

  /// Sets or clears a workspace's avatar; its owner and admins may
  /// (`spaces.metadata_patch` on `/profile/avatar` — `space_update` has no avatar).
  Future<void> setSpaceAvatar(String spaceId, String fileId) async {
    await patchSpaceMetadata(spaceId, [
      {'op': 'set', 'path': '/profile/avatar', 'value': fileId},
    ]);
  }

  /// Sets or clears an agent's or an app's avatar; its owner may
  /// (`bots.bot_edit` via `descriptor_patch.avatar`).
  Future<void> setBotAvatar(String botId, String fileId) async {
    await client.call(
      'bots',
      'bot_edit',
      body: {
        'bot': botId,
        'descriptor_patch': {'avatar': fileId},
      },
    );
  }

  /// The signed-in account's avatar (a file id), "" when it has none.
  Future<String> fetchMyAvatar() async {
    final profile = (await fetchMyMetadata())['profile'];
    return profile is Map ? '${profile['avatar'] ?? ''}'.trim() : '';
  }

  /// The picture an avatar reference points at: a stored file (its id or its
  /// `/v1/files/{id}/content` path) or a web address. Null when there is none.
  ImageProvider? avatarImage(String ref) {
    ref = ref.trim();
    if (ref.isEmpty) return null;
    if (ref.startsWith('http://') || ref.startsWith('https://')) {
      return NetworkImage(ref);
    }
    final id = RegExp(r'^(?:/v1/files/)?([0-9a-fA-F]{32})(?:/content)?$').firstMatch(ref)?.group(1);
    // A zero id is how the node writes "none".
    if (id == null || RegExp(r'^0+$').hasMatch(id)) return null;
    return NetworkImage(fileContentUrl(id), headers: authHeaders());
  }

  /// Upload a file (photos, gifs, audio, voice, video, documents) to a
  /// space/room. [bytes] are sent base64-encoded in the action body.
  Future<UploadedFile> uploadFile(
    String spaceId, {
    String roomId = '',
    required String name,
    required String mime,
    required Uint8List bytes,
    bool voice = false,
    int durationMs = 0,
    List<int> waveform = const [],
  }) async {
    final resp = await client.call(
      'spaces',
      'file_upload',
      body: {
        'space': spaceId,
        if (roomId.isNotEmpty) 'room': roomId,
        'name': name,
        'mime': mime,
        'data': base64Encode(bytes),
        // A recorded voice message keeps its length and wave, as in a direct chat.
        if (voice) 'voice': true,
        if (voice && durationMs > 0) 'duration_ms': durationMs,
        if (voice && waveform.isNotEmpty) 'waveform': waveform,
      },
      requestTimeout: const Duration(minutes: 3),
    );
    final m = resp.body as Map<String, dynamic>;
    return fileFrom(m);
  }

  /// Fetch a single file's metadata (`spaces.file_get`: {file} only).
  Future<UploadedFile> fetchFile(String fileId, {bool withData = false}) async {
    final resp = await client.call('spaces', 'file_get', body: {'file': fileId});
    final m = resp.body as Map<String, dynamic>;
    return fileFrom(m);
  }

  /// Download a file's full payload from `/v1/files/{id}/content`.
  Future<Uint8List> downloadFile(String fileId) async {
    // A file of this account that was opened before is read from this device (see BlobCache).
    final kept = await BlobCache.get(fileId);
    if (kept != null) return kept;
    final resp = await http.get(Uri.parse(fileContentUrl(fileId)), headers: authHeaders());
    if (resp.statusCode != 200) {
      throw ApiException('DOWNLOAD_FAILED', appL10n.downloadFailed2(resp.statusCode));
    }
    unawaited(BlobCache.put(fileId, resp.bodyBytes));
    return resp.bodyBytes;
  }

  /// Delete a file from a space/room.
  Future<void> deleteFile(String fileId) async {
    await client.call('spaces', 'file_delete', body: {'file': fileId});
  }

  /// List the files uploaded to a space/room (metadata only).
  Future<List<UploadedFile>> fetchSpaceFiles(String spaceId, {String? roomId, int limit = 100, int offset = 0}) async {
    final resp = await client.call(
      'spaces',
      'file_list',
      body: {
        'space': spaceId,
        if (roomId != null && roomId.isNotEmpty) 'room': roomId,
        'limit': limit,
        if (offset > 0) 'offset': offset,
      },
    );
    final list = (resp.body as Map?)?['files'] as List? ?? [];
    return list.whereType<Map<String, dynamic>>().map(fileFrom).toList();
  }

  UploadedFile fileFrom(Map<String, dynamic> m) {
    final raw = m['data'] as String? ?? '';
    Uint8List? bytes;
    if (raw.isNotEmpty) {
      try {
        bytes = base64Decode(raw);
      } catch (_) {}
    }
    final file = UploadedFile.fromJson(m);
    if (bytes == null) return file;
    return UploadedFile(
      id: file.id,
      name: file.name,
      mime: file.mime,
      size: file.size,
      ownerId: file.ownerId,
      spaceId: file.spaceId,
      roomId: file.roomId,
      public: file.public,
      contentUrl: file.contentUrl,
      createdAt: file.createdAt,
      bytes: bytes,
      detail: file.detail,
      voice: file.voice,
      durationMs: file.durationMs,
      waveform: file.waveform,
      kept: file.kept,
    );
  }

  Future<List<UploadedFile>> resolveAttachments(List<String> ids) async {
    if (ids.isEmpty) return const [];
    // Attached project folders ("folder:<id>") are the sender's shared folders.
    Map<String, Map<String, dynamic>> folders = const {};
    if (ids.any((id) => id.startsWith('folder:'))) {
      try {
        final list = (await actionMap('hostaccess', 'folders'))['folders'];
        folders = {
          if (list is List)
            for (final f in list)
              if (f is Map) 'folder:${f['id']}': f.cast<String, dynamic>(),
        };
      } catch (_) {}
    }
    final out = <UploadedFile>[];
    for (final id in ids) {
      if (id.startsWith('folder:')) {
        final f = folders[id] ?? const {};
        out.add(
          UploadedFile.fromJson({
            'id': id,
            'kind': 'folder',
            'mime': 'inode/directory',
            'name': f['name'] ?? appL10n.folder,
            'path': f['path'] == null ? null : '/workspace/${f['path']}',
            'access': f['access'],
          }),
        );
        continue;
      }
      try {
        out.add(await fetchFile(id));
      } catch (_) {}
    }
    return out;
  }
}
