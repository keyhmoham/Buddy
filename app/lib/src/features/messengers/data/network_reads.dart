import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/paged.dart';
import '../../../data/services/messenger_api.dart';
import '../../../domain/models/messenger_group.dart';
import '../../../domain/models/messenger_message.dart';

/// The person's contacts on a network, by the account they are signed in with.
final networkContactsProvider = FutureProvider.autoDispose
    .family<List<PersonRef>, ({MessengerApi api, String platform, String login})>(
      (ref, of) => of.api.contacts(of.platform, of.login),
    );

/// What was shared in a chat of a network, of one or more kinds (media, gif,
/// audio, voice, files, docs, links; with a space between), kind after kind.
typedef SharedAsk = ({MessengerApi api, String chat, String kinds});

final chatMediaProvider = AsyncNotifierProvider.autoDispose.family<ChatMedia, Paged<LibraryItem>, SharedAsk>(
  ChatMedia.new,
);

class ChatMedia extends PagedNotifier<LibraryItem> {
  ChatMedia(this.ask);
  final SharedAsk ask;

  /// A small chunk per request, so that each comes back fast.
  static const _chunk = 30;

  /// How often a chunk is asked for again quietly: a busy network answers on
  /// the second try.
  static const _quietRetries = 2;

  /// The kinds whose history is not used up, in the order they are listed,
  /// and where the first of them goes on.
  late final List<String> _left = ask.kinds.split(' ');
  String _next = '';

  @override
  Object idOf(LibraryItem item) => item;

  @override
  Future<({List<LibraryItem> items, bool more})> read(List<LibraryItem> before) async {
    // A kind with nothing (more) in it hands over to the next, so that one
    // tap or scroll always shows something new.
    while (_left.isNotEmpty) {
      final page = await _page(_left.first);
      _next = page.next;
      if (page.next.isEmpty) _left.removeAt(0);
      if (page.items.isNotEmpty) return (items: page.items, more: _left.isNotEmpty);
    }
    return (items: const <LibraryItem>[], more: false);
  }

  Future<LibraryPage> _page(String kind) async {
    for (var attempt = 0; ; attempt++) {
      try {
        return await ask.api.library(ask.chat, kind: kind, before: _next, limit: _chunk);
      } catch (_) {
        if (attempt >= _quietRetries || !ref.mounted) rethrow;
        await Future<void>.delayed(Duration(milliseconds: 500 * (attempt + 1)));
      }
    }
  }
}

/// The newest pictures of a chat and its links, for its profile. A network
/// without one of the two says nothing about it.
final sharedMediaProvider = FutureProvider.autoDispose
    .family<({List<LibraryItem> media, LibraryPage links}), ({MessengerApi api, String chat})>((ref, of) async {
      Future<LibraryPage> read(String kind, int limit) =>
          of.api.library(of.chat, kind: kind, limit: limit).catchError((_) => const LibraryPage());
      final (media, links) = await (read('media', 3), read('links', 1)).wait;
      return (
        media: [
          for (final item in media.items)
            if (item.media != null) item,
        ],
        links: links,
      );
    });
