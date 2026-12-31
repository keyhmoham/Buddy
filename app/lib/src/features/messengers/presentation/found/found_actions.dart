import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/widgets/app_form.dart' show askFirst;
import '../../../../design/widgets/app_sheet.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_message.dart';
import '../../../../shared/navigation/app_paths.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../mini_app/mini_app_page.dart';
import '../network_mark.dart';
import '../open_chat.dart';
import 'found_sheets.dart';
import 'messenger_links.dart';
import 'network_search.dart';

/// Something found, with what can be done to it.
typedef FoundHere = ({FoundAt found, FoundActions actions});

/// The reels, on [start]; and the stories of [rings], on the one at [first].
typedef ReelsHere = ({FoundAt? start, FoundActions actions});
typedef StoriesHere = ({List<FoundAt> rings, int first, FoundActions actions, bool atHome});

/// What a tap on something found does: a post opens on its own, a chat of the person opens, a public chat is looked at
/// first, a mini app starts, and everything else a network shows is drawn on a page of Tooti's own.
class FoundActions {
  const FoundActions(this.search);
  final NetworkSearch search;

  MessengerRepository get _repo => search.repo;
  MessengerFinder get _finder => search.finder;

  Future<void> open(BuildContext context, FoundAt f) async {
    search.adTapped(f);
    if (f.hit.message != null && f.hit.open != 'page') {
      await showAppSheet<void>(
        context,
        FoundPostSheet(
          found: f,
          api: _repo.api,
          onOpenChat: canGoTo(f.hit) ? (c) => unawaited(go(c, f)) : null,
          onLink: (c, u) => unawaited(link(c, u)),
          onLeave: (c, u) => unawaited(leave(c, u)),
        ),
      );
      return;
    }
    await go(context, f);
  }

  static bool canGoTo(Found h) => h.chatId.isNotEmpty || (h.open.isNotEmpty && h.open != 'link');

  /// Goes to the chat, person or app of [f] itself; when [f] is a message in it, to that message.
  Future<void> go(BuildContext context, FoundAt f) async {
    final h = f.hit;
    final platform = f.source.platform, login = f.source.login;
    if (h.suspicious && !await _sure(context, h)) return;
    if (!context.mounted) return;
    try {
      if (h.chatId.isNotEmpty && h.open != 'app') {
        return await openMessengerChat(context, _repo, h.chatId, at: h.message);
      }
      switch (h.open) {
        case 'chat':
          await openMessengerChat(context, _repo, h.chatId);
        case 'start':
          final chat = await _finder.startFound(platform, login, h.id);
          if (context.mounted) await openMessengerChat(context, _repo, chat);
        case 'peek':
          await _look(context, f);
        case 'app':
          final r = await _finder.openFoundApp(platform, login, h.id);
          if (!context.mounted) return;
          await (r.webApp ? showMiniApp(context, title: h.title, signedUrl: r.url) : link(context, r.url));
        case 'page':
          await _openPage(context, f);
        default:
          if (h.url.isNotEmpty) await link(context, h.url);
      }
    } on GatewayException catch (e) {
      if (context.mounted) say(context, e.message);
    }
  }

  /// Joins a public channel or group from its row, without opening it.
  Future<void> join(BuildContext context, FoundAt f) async {
    if (f.hit.suspicious && !await _sure(context, f.hit)) return;
    try {
      String id;
      try {
        id = await _finder.joinFound(f.source.platform, f.source.login, f.hit.id);
      } on GatewayException {
        // The id is only good while the node's session that found it lives; the public name is good after it too.
        if (f.hit.handle.isEmpty || f.hit.handle == f.hit.id) rethrow;
        id = await _finder.joinFound(f.source.platform, f.source.login, f.hit.handle);
      }
      search.deeds.joined(f);
      if (context.mounted) {
        say(
          context,
          id.isEmpty
              ? inlineText(
                  context,
                  'Joined. It opens in the network’s own app.',
                  'عضو شدید. در برنامه‌ی خود شبکه باز می‌شود.',
                )
              : inlineText(context, 'Joined. It is in your chats now.', 'عضو شدید. حالا در گفتگوهای شماست.'),
        );
      }
      await _repo.refreshChats();
    } on GatewayException catch (e) {
      if (context.mounted) say(context, e.message);
    }
  }

  /// Whether [join] can join it: a public chat of a network the person has an account on.
  static bool canJoin(FoundAt f) =>
      f.hit.open == 'peek' && !f.hit.joined && f.source.login.isNotEmpty && f.hit.message == null;

  /// The page of [f], whatever a tap on it usually does.
  Future<void> openPage(BuildContext context, FoundAt f) => _openPage(context, f);

  /// The page of who wrote [f].
  Future<void> openAuthor(BuildContext context, FoundAt f) async {
    final h = f.hit;
    if (h.author.isEmpty) return;
    await _openPage(
      context,
      FoundAt(
        f.source,
        Found(
          kind: FindKinds.people,
          id: h.author,
          title: h.title,
          handle: h.handle,
          avatar: h.avatar,
          verified: h.verified,
          open: 'page',
        ),
      ),
    );
  }

  Future<void> _openPage(BuildContext context, FoundAt f) =>
      AppRoutes.current.open(context, address(f), known: here(f));

  /// What a page of [f] opened from here starts with.
  FoundHere here(FoundAt f) => (found: f, actions: this);

  /// The address of the page of [f], on its tab [tab].
  String address(FoundAt f, {String tab = ''}) =>
      AppPaths.found(f.source.platform, f.hit.kind, f.hit.id, tab: tab, login: loginOf(f.source));

  /// The account that an address has to name: none where the person has only
  /// one on the network.
  String loginOf(FindSource source) =>
      search.sources.where((s) => s.platform == source.platform).length > 1 ? source.login : '';

  /// The comments of a post: over it on a phone, beside it on a wide window,
  /// where the video goes on in sight.
  Future<void> openTalk(BuildContext context, FoundAt post) => AppRoutes.current.open(
    context,
    AppPaths.postTalk(post.source.platform, post.hit.id, login: loginOf(post.source)),
    known: here(post),
  );

  /// The short videos of the person's networks, on [start] when a tap on that
  /// one led here.
  Future<void> openReels(BuildContext context, {FoundAt? start}) =>
      AppRoutes.current.open(context, reelAddress(start), known: (start: start, actions: this));

  String reelAddress(FoundAt? reel) => reel == null
      ? AppPaths.reels()
      : AppPaths.reels(network: reel.source.platform, id: reel.hit.id, login: loginOf(reel.source));

  /// The stories of [rings], on the one at [at]; the others follow it.
  /// [atHome]: they are opened from the page of who told them, so that is
  /// where their name leads back to.
  Future<void> openStories(BuildContext context, List<FoundAt> rings, int at, {bool atHome = false}) => AppRoutes
      .current
      .open(context, storyAddress(rings[at]), known: (rings: rings, first: at, actions: this, atHome: atHome));

  String storyAddress(FoundAt ring) => AppPaths.stories(ring.source.platform, ring.hit.id, login: loginOf(ring.source));

  /// A link in something found. One to a page Tooti can draw opens here.
  Future<void> link(BuildContext context, String url) async {
    final u = Uri.tryParse(url);
    if (u != null && await openLink(context, u)) return;
    if (context.mounted) await leave(context, url);
  }

  /// Opens a link to a chat, a person or a page of a messenger here. False when it is none, when the person has no account
  /// that can show it, or when the network does not know it: the browser has it then. [login] is the account to ask first.
  Future<bool> openLink(BuildContext context, Uri u, {String login = ''}) async {
    final l = messengerLinkOf(u);
    if (l == null) return false;
    final all = [
      for (final s in search.sources)
        if (s.platform == l.platform && (l.how == LinkOpens.page || s.login.isNotEmpty)) s,
    ];
    final source = all.where((s) => s.login == login).firstOrNull ?? all.firstOrNull;
    if (source == null) return false;
    try {
      switch (l.how) {
        case LinkOpens.page:
          await _openPage(
            context,
            FoundAt(source, Found(kind: _kindOf(l.target), id: l.target, title: '', open: 'page', url: '$u')),
          );
        case LinkOpens.start:
          final id = await _finder.startFound(l.platform, source.login, l.target);
          if (id.isEmpty) return false;
          if (context.mounted) await openMessengerChat(context, _repo, id);
        case LinkOpens.look:
          await _look(
            context,
            FoundAt(source, Found(kind: FindKinds.channels, id: l.target, title: '', open: 'peek', url: '$u')),
            message: l.message,
          );
      }
      return true;
    } on GatewayException {
      return false;
    }
  }

  static String _kindOf(String target) => switch (target) {
    _ when target.startsWith('#') => FindKinds.tag,
    _ when target.startsWith('post:') => FindKinds.posts,
    _ when target.contains('/app.bsky.feed.post/') => FindKinds.posts,
    _ when target.contains('/app.bsky.feed.generator/') => FindKinds.feeds,
    _ when target.contains('/app.bsky.graph.starterpack/') => FindKinds.packs,
    _ when target.contains('/app.bsky.graph.list/') => FindKinds.lists,
    _ => FindKinds.people,
  };

  /// Likes, reposts or follows, or takes it back; deleting asks first.
  Future<void> act(BuildContext context, FoundAt f, String act) async {
    if (!_canAct(context, f)) return;
    if (act == FoundActs.delete) {
      final sure = await askFirst(
        context,
        title: inlineText(context, 'Delete this post?', 'این پست حذف شود؟'),
        text: inlineText(
          context,
          'It is deleted on ${networkName(f.source.platform)} too, and cannot be brought back.',
          'از ${networkName(f.source.platform)} هم حذف می‌شود و برنمی‌گردد.',
        ),
        action: inlineText(context, 'Delete', 'حذف'),
        forGood: true,
      );
      if (!sure) return;
    }
    final said = await search.deeds.toggle(f, act);
    if (said.isNotEmpty && context.mounted) say(context, said);
  }

  /// Writes an answer to a post, or a post of the person's own that quotes it. Null when they left it.
  Future<Found?> reply(BuildContext context, FoundAt f, {bool quote = false}) async {
    if (!_canAct(context, f)) return null;
    final mine = await showAppSheet<Found>(
      context,
      FoundReplySheet(
        found: f,
        api: _repo.api,
        quote: quote,
        onSend: (t) => _finder.replyToFound(f.source.platform, f.source.login, f.hit.id, t, quote: quote),
      ),
    );
    if (mine == null) return null;
    if (!quote) search.deeds.replied(f);
    if (context.mounted) {
      say(
        context,
        quote ? inlineText(context, 'Posted.', 'منتشر شد.') : inlineText(context, 'Reply posted.', 'پاسخ منتشر شد.'),
      );
    }
    return mine;
  }

  /// Acting takes an account on the network; without one the way to connect it is offered.
  bool _canAct(BuildContext context, FoundAt f) {
    if (f.source.login.isNotEmpty) return true;
    final net = networkName(f.source.platform);
    context.showMessage(
      inlineText(context, 'Connect your $net account to do that.', 'برای این کار حساب $net خود را وصل کنید.'),
      action: (
        label: inlineText(context, 'Connect', 'اتصال'),
        onPressed: () => context.mounted ? unawaited(AppRoutes.current.open(context, AppPaths.messengers)) : null,
      ),
    );
    return false;
  }

  /// A chat with the person of a page. Without an account on their network, connecting one comes first.
  Future<void> write(BuildContext context, FoundAt f) async {
    if (!_canAct(context, f)) return;
    try {
      final id = await _finder.startFound(f.source.platform, f.source.login, f.hit.id);
      if (context.mounted) await openMessengerChat(context, _repo, id);
    } on GatewayException catch (e) {
      if (context.mounted) say(context, e.message);
    }
  }

  /// Sends the message that opens a chat, and opens it. Whether it was sent.
  Future<bool> firstMessage(BuildContext context, FoundAt f, String text) async {
    final String id;
    try {
      id = await _finder.firstMessage(f.source.platform, f.source.login, f.hit.id, text);
    } on GatewayException catch (e) {
      if (context.mounted) say(context, e.message);
      return false;
    }
    try {
      if (context.mounted) await openMessengerChat(context, _repo, id);
    } on GatewayException {
      if (context.mounted) {
        say(
          context,
          inlineText(context, 'Sent. The chat shows in a moment.', 'فرستاده شد. گفتگو کمی بعد نشان داده می‌شود.'),
        );
      }
    }
    return true;
  }

  /// Leaves Tooti for a web page.
  Future<void> leave(BuildContext context, String url) async {
    final u = Uri.tryParse(url);
    final ok =
        u != null &&
        (u.scheme == 'https' || u.scheme == 'http') &&
        await launchUrl(u, mode: LaunchMode.externalApplication).catchError((Object _) => false);
    if (!ok && context.mounted) say(context, inlineText(context, 'Could not open that link.', 'این پیوند باز نشد.'));
  }

  /// Shows a public chat with a Join button where the composer goes.
  Future<void> _look(BuildContext context, FoundAt f, {String message = ''}) async {
    var h = f.hit;
    final platform = f.source.platform, login = f.source.login;
    FoundPeek peek;
    // What the network knew the chat by is what it is joined by: the peeked chat's own id is Tooti's, not the network's.
    var target = h.id;
    try {
      peek = await _finder.peekFound(platform, login, target);
    } on GatewayException {
      // The id is only good while the node's session that found it lives; the public name is good after it too.
      if (h.handle.isEmpty || h.handle == h.id) rethrow;
      peek = await _finder.peekFound(platform, login, target = h.handle);
    }
    if (!context.mounted) return;
    final chat = peek.chat;
    if (h.title.isEmpty) {
      // From a link: what it is called is known only now.
      h = Found(
        kind: chat.kind == 'channel' ? FindKinds.channels : FindKinds.groups,
        id: h.id,
        title: chat.title,
        avatar: chat.avatar,
        members: chat.members,
        open: h.open,
        url: h.url,
      );
    }
    final at =
        h.message ??
        (message.isEmpty
            ? null
            : BridgedMessage(
                id: message,
                chatId: chat.id,
                sender: const BridgedSender(id: '', name: ''),
                kind: 'text',
                body: '',
                ts: 0,
              ));
    Future<String> join() async {
      final id = await _finder.joinFound(platform, login, target);
      for (var i = 0; id.isNotEmpty && i < 6 && !_repo.chats.any((c) => c.id == id); i++) {
        if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 500));
        await _repo.refreshChats();
      }
      return id;
    }

    if (peek.joined) return openMessengerChat(context, _repo, chat.id, at: at);
    if (!peek.canRead) {
      final joined = await showAppSheet<String>(
        context,
        FoundInfoSheet(found: FoundAt(f.source, h), peek: peek, api: _repo.api, onJoin: peek.canJoin ? join : null),
      );
      if (joined != null && joined.isNotEmpty && context.mounted) await openMessengerChat(context, _repo, joined);
      return;
    }
    _repo.visit(Visit(chat, join: join, onLeft: () => unawaited(_finder.forgetKept(chat.id))));
    if (at != null) _repo.goTo(chat.id, at);
    showMessengerChat(context, _repo, chat);
  }

  /// A message this device keeps: its chat opens.
  Future<void> openKept(BuildContext context, KeptMessage k) =>
      openMessengerChat(context, _repo, k.chatId, at: k.message);

  Future<bool> _sure(BuildContext context, Found h) => askFirst(
    context,
    title: h.warning == 'fake'
        ? inlineText(context, 'Marked as fake', 'با برچسب جعلی')
        : inlineText(context, 'Marked as a scam', 'با برچسب کلاهبرداری'),
    text: inlineText(
      context,
      'The network warns people about “${h.title}”. Do not send it money or codes.',
      'این شبکه درباره‌ی «${h.title}» هشدار داده است. برای آن پول یا کد نفرستید.',
    ),
    action: inlineText(context, 'Open anyway', 'با این حال باز شود'),
    cancel: inlineText(context, 'Go back', 'بازگشت'),
  );

  static void say(BuildContext context, String text) => context.showMessage(text);
}

/// Asks before a search is paid for. The price is Telegram's, for this one search.
Future<bool> confirmStars(BuildContext context, FindSlot slot) {
  final n = slot.quota?.stars ?? 0, net = networkName(slot.source.platform);
  return askFirst(
    context,
    title: inlineText(context, 'Pay $n Stars for this search?', 'برای این جستجو $n استار پرداخت شود؟'),
    text: inlineText(
      context,
      'Your free searches for today are used up. $net takes $n Stars from your own balance there, for “${slot.query}” only.',
      'جستجوهای رایگان امروز تمام شده است. $net برای «${slot.query}» یک بار $n استار از موجودی خودتان کم می‌کند.',
    ),
    action: inlineText(context, 'Pay $n Stars', 'پرداخت $n استار'),
  );
}
