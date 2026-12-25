import 'dart:async';

import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../app_dependencies.dart';
import '../../../core/network/messenger_api.dart';
import '../../../data/models/messenger.dart';
import '../../../data/models/messenger_find.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../shared/widgets/overlay_panels.dart';
import '../../bridges/bridged_summary.dart';
import '../../bridges/mini_app/mini_app_page.dart';
import '../../bridges/network_mark.dart';
import '../../messenger/presentation/chat_page.dart';
import '../explore_text.dart';
import 'found_sheets.dart';
import 'network_search.dart';

/// What a tap on something found does: a post opens on its own, a chat of the person opens, a public chat is looked at
/// first, a mini app starts, the rest opens where the network shows it.
class FoundActions {
  const FoundActions(this.dependencies, this.search);
  final AppDependencies dependencies;
  final NetworkSearch search;

  MessengerRepository get _repo => search.repo;
  MessengerFinder get _finder => search.finder;

  Future<void> open(BuildContext context, FoundAt f) async {
    search.adTapped(f);
    if (f.hit.message != null) {
      await showAppSheet<void>(context, FoundPostSheet(found: f, api: _repo.api, onOpenChat: canGoTo(f.hit) ? (c) => unawaited(go(c, f)) : null, onLink: (c, u) => unawaited(link(c, u))));
      return;
    }
    await go(context, f);
  }

  static bool canGoTo(Found h) => h.chatId.isNotEmpty || (h.open.isNotEmpty && h.open != 'link');

  /// Goes to the chat, person or app of [f] itself, also when [f] is a post in it.
  Future<void> go(BuildContext context, FoundAt f) async {
    final h = f.hit;
    final platform = f.source.platform, login = f.source.login;
    if (h.suspicious && !await _sure(context, h)) return;
    if (!context.mounted) return;
    try {
      if (h.chatId.isNotEmpty && h.open != 'app') return await _openChat(context, h.chatId);
      switch (h.open) {
        case 'chat':
          await _openChat(context, h.chatId);
        case 'start':
          await _openChat(context, await _finder.startFound(platform, login, h.id));
        case 'peek':
          await _look(context, f);
        case 'app':
          final r = await _finder.openFoundApp(platform, login, h.id);
          if (!context.mounted) return;
          await (r.webApp ? showMiniApp(context, title: h.title, signedUrl: r.url) : link(context, r.url));
        default:
          await link(context, h.url);
      }
    } on GatewayException catch (e) {
      if (context.mounted) _say(context, e.message);
    }
  }

  Future<void> link(BuildContext context, String url) async {
    final u = Uri.tryParse(url);
    final ok = u != null && (u.scheme == 'https' || u.scheme == 'http') && await launchUrl(u, mode: LaunchMode.externalApplication).catchError((Object _) => false);
    if (!ok && context.mounted) _say(context, exploreText(context, 'Could not open that link.', 'این پیوند باز نشد.'));
  }

  /// A chat of the person. One the list has not brought yet is read by itself.
  Future<void> _openChat(BuildContext context, String id) async {
    if (id.isEmpty) return;
    var chat = _repo.chat(id);
    if (chat == null) {
      await _repo.refreshChats();
      chat = _repo.chat(id);
    }
    if (chat == null) {
      chat = await _repo.api.chat(id);
      if (chat == null) {
        if (context.mounted) _say(context, exploreText(context, 'That chat is not here yet. Try again in a moment.', 'این گفتگو هنوز نرسیده است. کمی بعد دوباره امتحان کنید.'));
        return;
      }
      _repo.visit(Visit(chat));
    }
    if (context.mounted) await _show(context, chat);
  }

  Future<void> _show(BuildContext context, BridgedChat chat) => showChat(context, dependencies, summaryOfBridged(chat, imageUrl: _repo.api.mediaUrlNow(chat.avatar) ?? ''));

  /// Shows a public chat with a Join button where the composer goes.
  Future<void> _look(BuildContext context, FoundAt f) async {
    final h = f.hit;
    final platform = f.source.platform, login = f.source.login;
    FoundPeek peek;
    try {
      peek = await _finder.peekFound(platform, login, h.id);
    } on GatewayException {
      // The id is only good while the node's session that found it lives; the public name is good after it too.
      if (h.handle.isEmpty || h.handle == h.id) rethrow;
      peek = await _finder.peekFound(platform, login, h.handle);
    }
    if (!context.mounted) return;
    final chat = peek.chat;
    Future<String> join() async {
      final id = await _finder.joinFound(platform, login, chat.id);
      for (var i = 0; id.isNotEmpty && i < 6 && !_repo.chats.any((c) => c.id == id); i++) {
        if (i > 0) await Future<void>.delayed(const Duration(milliseconds: 500));
        await _repo.refreshChats();
      }
      return id;
    }

    if (peek.joined) return _openChat(context, chat.id);
    if (!peek.canRead) {
      final joined = await showAppSheet<String>(context, FoundInfoSheet(found: f, peek: peek, api: _repo.api, onJoin: peek.canJoin ? join : null));
      if (joined != null && joined.isNotEmpty && context.mounted) await _openChat(context, joined);
      return;
    }
    _repo.visit(Visit(chat, join: join));
    await _show(context, chat);
    final stayed = _repo.chats.any((c) => c.id == chat.id);
    _repo.endVisit(chat.id);
    if (!stayed) unawaited(_finder.forgetKept(chat.id));
  }

  /// A message this device keeps: its chat opens.
  Future<void> openKept(BuildContext context, KeptMessage k) => _openChat(context, k.chatId);

  Future<bool> _sure(BuildContext context, Found h) async =>
      await showDialog<bool>(
        context: context,
        builder: (c) => AlertDialog(
          icon: const Icon(Icons.gpp_maybe_outlined),
          title: Text(h.warning == 'fake' ? exploreText(c, 'Marked as fake', 'با برچسب جعلی') : exploreText(c, 'Marked as a scam', 'با برچسب کلاهبرداری')),
          content: Text(exploreText(c, 'The network warns people about “${h.title}”. Do not send it money or codes.', 'این شبکه درباره‌ی «${h.title}» هشدار داده است. برای آن پول یا کد نفرستید.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(exploreText(c, 'Go back', 'بازگشت'))),
            TextButton(onPressed: () => Navigator.pop(c, true), child: Text(exploreText(c, 'Open anyway', 'با این حال باز شود'))),
          ],
        ),
      ) ??
      false;

  static void _say(BuildContext context, String text) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
}

/// Asks before a search is paid for. The price is Telegram's, for this one search.
Future<bool> confirmStars(BuildContext context, FindSlot slot) async =>
    await showDialog<bool>(
      context: context,
      builder: (c) {
        final n = slot.quota?.stars ?? 0;
        final net = networkName(slot.source.platform);
        return AlertDialog(
          icon: const Icon(Icons.star_rounded),
          title: Text(exploreText(c, 'Pay $n Stars for this search?', 'برای این جستجو $n استار پرداخت شود؟')),
          content: Text(exploreText(c, 'Your free searches for today are used up. $net takes $n Stars from your own balance there, for “${slot.query}” only.', 'جستجوهای رایگان امروز تمام شده است. $net برای «${slot.query}» یک بار $n استار از موجودی خودتان کم می‌کند.')),
          actions: [
            TextButton(onPressed: () => Navigator.pop(c, false), child: Text(exploreText(c, 'Cancel', 'انصراف'))),
            FilledButton(onPressed: () => Navigator.pop(c, true), child: Text(exploreText(c, 'Pay $n Stars', 'پرداخت $n استار'))),
          ],
        );
      },
    ) ??
    false;
