import 'dart:convert' show jsonEncode;

import '../../core/l10n/l10n.dart';
import 'rich_post_blocks.dart';
import 'rich_post_parser.dart';

/// The `:::post` directive that shares a feed post into a chat: it carries
/// the post's id, its author ([authorId], [name], [handle], [avatar]) and its
/// [body], so the chat shows it as a card with a "Forwarded from" tag.
String forwardedPostMarkup({
  required String id,
  required String authorId,
  required String body,
  String name = '',
  String handle = '',
  String avatar = '',
}) =>
    ':::post ${jsonEncode({
      'id': id,
      'author_id': authorId,
      if (name.isNotEmpty) 'name': name,
      if (handle.isNotEmpty) 'handle': handle,
      if (avatar.isNotEmpty) 'avatar': avatar,
      'body': body,
    })}';

/// Caps nested `:::post` / forward expansion so a hostile or cyclic body
/// cannot blow the stack while a chat-list tile is building (release
/// ErrorWidget = grey box under the Chats chrome).
const _markupPreviewMaxDepth = 6;

/// A one-line, plain-text summary of a markup [source] for chat lists and
/// notifications: directives become words ("Forwarded post", "Chart") and
/// markup characters are dropped.
///
/// Never throws: chat tiles call this during [State.build], and an exception
/// here becomes Flutter's grey [ErrorWidget] for the whole list row.
String markupPreview(String source, {int depth = 0}) {
  if (depth > _markupPreviewMaxDepth) {
    return _plainPreviewFallback(source);
  }
  try {
    final parts = <String>[];
    for (final b in parseRichMarkdown(source)) {
      final text = switch (b.kind) {
        BlockKind.forward => () {
            final d = b.data ?? const {};
            final who = '${d['name'] ?? ''}'.isNotEmpty
                ? '${d['name']}'
                : '${d['handle'] ?? ''}'.isNotEmpty
                    ? '@${d['handle']}'
                    : '';
            final inner =
                markupPreview('${d['body'] ?? ''}', depth: depth + 1);
            return [
              who.isEmpty ? appL10n.forwardedPostPlain : appL10n.forwardedPostFrom(who),
              if (inner.isNotEmpty) inner,
            ].join(': ');
          }(),
        BlockKind.chart => appL10n.chart,
        BlockKind.callout => [
            b.tone,
            for (final run in b.inline) run.map((t) => t.text).join(),
          ].join(' '),
        BlockKind.image => appL10n.photo,
        BlockKind.video => appL10n.video,
        BlockKind.audio => appL10n.audio2,
        BlockKind.card => b.card?.target ?? '',
        BlockKind.divider => '',
        BlockKind.code => b.code ?? '',
        BlockKind.table => [
            for (final row in b.rows ?? const <List<InlineToken>>[])
              row.map((t) => t.text).join(' '),
          ].join(' '),
        _ => [
            for (final run in b.inline) run.map((t) => t.text).join(),
          ].join(' '),
      };
      if (text.trim().isNotEmpty) parts.add(text.trim());
    }
    return parts.join(' ').replaceAll(RegExp(r'\s+'), ' ').trim();
  } catch (_) {
    return _plainPreviewFallback(source);
  }
}

String _plainPreviewFallback(String source) {
  var text = source.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (text.length > 160) text = '${text.substring(0, 160)}…';
  return text;
}

/// The readable text of a markup [source], one block per paragraph, for
/// sharing a post outside the app.
String markupPlainText(String source) {
  String run(List<InlineToken> r) => r.map((t) => t.text).join();
  return [
    for (final b in parseRichMarkdown(source))
      switch (b.kind) {
        BlockKind.bulletList => b.inline.map((r) => '• ${run(r)}').join('\n'),
        BlockKind.orderedList => [
            for (var i = 0; i < b.inline.length; i++)
              '${i + 1}. ${run(b.inline[i])}'
          ].join('\n'),
        BlockKind.quote || BlockKind.callout =>
          '“${b.inline.map(run).join(' ')}”',
        BlockKind.image || BlockKind.video || BlockKind.audio => b.url ?? '',
        BlockKind.code => b.code ?? '',
        BlockKind.table =>
          (b.rows ?? const <List<InlineToken>>[])
              .map((r) => r.map((t) => t.text).join(' · '))
              .join('\n'),
        BlockKind.card => b.card?.target ?? '',
        BlockKind.forward => markupPlainText('${b.data?['body'] ?? ''}'),
        BlockKind.chart || BlockKind.divider => '',
        _ => b.inline.map(run).join('\n'),
      },
  ].where((l) => l.trim().isNotEmpty).join('\n\n');
}
