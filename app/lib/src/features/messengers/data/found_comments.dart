import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/services/messenger_api.dart';
import '../../../domain/models/found_at.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_find.dart';

/// The answers to a post as far as they were read, and which of their own answers are open.
@immutable
class PostTalk {
  const PostTalk({
    this.post,
    this.hits = const [],
    this.next = '',
    this.error = '',
    this.loading = false,
    this.asked = false,
    this.under = const {},
  });

  /// The post itself, when it was asked for too.
  final Found? post;
  final List<Found> hits;
  final String next, error;
  final bool loading, asked;

  /// By the id of a comment whose answers were asked for: where they go on (empty: all are here), and whether they are on their way.
  final Map<String, ({String next, bool loading})> under;

  PostTalk copyWith({
    Found? post,
    List<Found>? hits,
    String? next,
    String? error,
    bool? loading,
    bool? asked,
    Map<String, ({String next, bool loading})>? under,
  }) => PostTalk(
    post: post ?? this.post,
    hits: hits ?? this.hits,
    next: next ?? this.next,
    error: error ?? this.error,
    loading: loading ?? this.loading,
    asked: asked ?? this.asked,
    under: under ?? this.under,
  );
}

/// The talk under a post of a network whose comments are short answers, not posts of their own. [whole] also reads the post.
typedef TalkAsk = ({MessengerFinder finder, FoundAt found, bool whole});

final postTalkProvider = NotifierProvider.autoDispose.family<PostTalkReader, PostTalk, TalkAsk>(PostTalkReader.new);

class PostTalkReader extends Notifier<PostTalk> {
  PostTalkReader(this.of);
  final TalkAsk of;

  Future<FoundPage> _ask(String target, String cursor, {bool hitsOnly = true}) =>
      of.finder.foundPage(of.found.source.platform, of.found.source.login, target, cursor: cursor, hitsOnly: hitsOnly);

  @override
  PostTalk build() {
    unawaited(Future.microtask(more));
    return const PostTalk(loading: true);
  }

  /// The first comments, or the next ones; also after a failure.
  Future<void> more() async {
    if (!ref.mounted || state.loading && state.asked) return;
    final first = !state.asked, from = state.next;
    state = state.copyWith(loading: true, error: '');
    try {
      final page = await _ask(of.found.hit.id, from, hitsOnly: !(first && of.whole));
      if (!ref.mounted) return;
      final known = {for (final h in state.hits) h.id};
      state = state.copyWith(
        post: page.about,
        hits: [
          ...state.hits,
          for (final h in page.hits)
            if (known.add(h.id)) h,
        ],
        next: page.next == from ? '' : page.next,
        loading: false,
        asked: true,
      );
    } on GatewayException catch (e) {
      if (ref.mounted) state = state.copyWith(loading: false, error: e.message);
    }
  }

  /// Shows the answers to [comment], or more of them, right under it.
  Future<void> open(Found comment) async {
    final id = comment.id, was = state.under[id];
    if (was != null && (was.loading || was.next.isEmpty)) return;
    _under(id, (next: was?.next ?? '', loading: true));
    try {
      final page = await _ask(id, was?.next ?? '');
      if (!ref.mounted) return;
      final hits = [...state.hits], known = {for (final h in hits) h.id};
      var at = hits.indexWhere((h) => h.id == id) + 1;
      while (at < hits.length && hits[at].depth > comment.depth) {
        at++;
      }
      hits.insertAll(at, [
        for (final h in page.hits)
          if (known.add(h.id)) h.depth > comment.depth ? h : h.under(comment.depth + 1),
      ]);
      state = state.copyWith(hits: hits);
      _under(id, (next: page.next == was?.next ? '' : page.next, loading: false));
    } on GatewayException catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(under: {...state.under}..remove(id), error: e.message);
    }
  }

  void _under(String id, ({String next, bool loading}) how) => state = state.copyWith(under: {...state.under, id: how});

  /// Writes a comment under the post, or an answer to [to]. Throws what the network said when it refuses.
  Future<void> write(String text, {Found? to}) async {
    final mine = await of.finder.replyToFound(
      of.found.source.platform,
      of.found.source.login,
      (to ?? of.found.hit).id,
      text,
    );
    if (!ref.mounted) return;
    final hits = [...state.hits];
    if (to == null) {
      hits.insert(0, mine);
    } else {
      final at = hits.indexWhere((h) => h.id == to.id);
      hits.insert(at + 1, mine.under(1));
    }
    state = state.copyWith(hits: hits);
  }
}
