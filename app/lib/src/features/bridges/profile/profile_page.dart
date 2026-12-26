import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/network/cached_image.dart';
import '../../../core/network/messenger_api.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../data/models/messenger.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../shared/widgets/avatar.dart';
import '../../../shared/widgets/page_app_bar.dart';
import '../../explore/explore_text.dart';
import '../chat/message_bubble.dart' show senderColor;
import '../groups/group_info_page.dart';
import '../../local_messenger/room_sync.dart' show isLocalChat;
import 'profile_widgets.dart';

/// Opens the profile of a chat (a person, group or channel), or of one participant [userId] seen in it.
/// [onMessage] opens the direct chat that "Message" made; without it the page just closes after making it.
/// What the page returns is [leftGroup] when the person left the group, so the chat under it closes too.
Future<String?> openChatProfile(
  BuildContext context, {
  required MessengerRepository repo,
  required MessengerApi api,
  required String chatId,
  String userId = '',
  Future<void> Function(String chatId)? onMessage,
}) {
  final chat = repo.chat(chatId);
  if (chat == null || isLocalChat(chatId)) return Future.value();
  final platform = repo.platforms.where((p) => p.id == chat.platform).firstOrNull;
  final Widget page = userId.isEmpty && chat.kind != 'dm'
      ? GroupInfoPage(repo: repo, api: api, chatId: chatId, platform: platform, onMessage: onMessage)
      : ProfilePage(repo: repo, api: api, chatId: chatId, userId: userId, platform: platform, onMessage: onMessage);
  return Navigator.of(context).push<String>(MaterialPageRoute(builder: (_) => page));
}

Future<void> openProfileUrl(BuildContext context, String url) async {
  final u = Uri.tryParse(url);
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return;
  try {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (_) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.couldNotOpenThatLink)));
  }
}

/// A person's profile, drawn the way Telegram draws one: picture, name, status, a row of actions, then what the network
/// says about them. Everything shown is something the network answered; the page never fills a gap.
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, required this.repo, required this.api, required this.chatId, this.userId = '', this.platform, this.onMessage});
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final String userId;
  final MessengerPlatform? platform;
  final Future<void> Function(String chatId)? onMessage;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  BridgedProfile? _profile;
  String _error = '';
  bool _busy = false;

  BridgedChat? get _chat => widget.repo.chat(widget.chatId);

  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_changed);
    unawaited(_load());
  }

  @override
  void dispose() {
    widget.repo.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  Future<void> _load() async {
    try {
      final p = await widget.api.profile(widget.chatId, userId: widget.userId);
      if (mounted) {
        setState(() {
          _profile = p;
          _error = '';
        });
      }
    } on GatewayException catch (e) {
      if (mounted && _profile == null) setState(() => _error = e.message);
    }
  }

  void _snack(String text) {
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  Future<void> _message(BridgedProfile p) async {
    final chat = _chat;
    if (chat == null || _busy) return;
    setState(() => _busy = true);
    try {
      final api = widget.api;
      // The node says how the network addresses the person; an older one takes the id the person has in the chat.
      final id = p.messageTo.isNotEmpty && api is MessengerFinder
          ? await (api as MessengerFinder).startFound(chat.platform, chat.loginId, p.messageTo)
          : await api.startDm(chat.platform, chat.loginId, widget.userId);
      await widget.repo.refreshChats();
      if (!mounted) return;
      final open = widget.onMessage;
      Navigator.of(context).pop();
      if (open != null && id != widget.chatId) await open(id);
    } on GatewayException catch (e) {
      _snack(e.message);
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _mute(BridgedChat chat) async {
    try {
      await widget.repo.setChatPrefs(chat.id, muted: !chat.muted);
    } on GatewayException catch (e) {
      _snack(e.message);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      appBar: PageAppBar(title: Text(exploreText(context, widget.userId.isEmpty ? 'Info' : 'Contact info', widget.userId.isEmpty ? 'اطلاعات' : 'اطلاعات مخاطب'))),
      body: SafeArea(
        child: p == null
            ? Center(
                child: _error.isEmpty
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(padding: const EdgeInsets.all(AppSpacing.lg), child: Text(_error, textAlign: TextAlign.center)),
                        TextButton(onPressed: _load, child: Text(context.l10n.tryAgain)),
                      ]),
              )
            : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.only(bottom: AppSpacing.xl), children: _body(context, p))),
      ),
    );
  }

  List<Widget> _body(BuildContext context, BridgedProfile p) {
    final chat = _chat;
    final network = widget.platform?.name ?? p.platform;
    final url = p.avatar.isEmpty ? null : widget.api.mediaUrlNow(p.avatar);
    final scheme = Theme.of(context).colorScheme;
    final status = presenceText(context, p.presence);
    final rows = profileInfoRows(context, p, openUrl: (u) => unawaited(openProfileUrl(context, u)));
    return [
      ProfileHero(
        avatar: ProfileAvatar(name: p.name, id: widget.userId.isEmpty ? widget.chatId : widget.userId, url: url, radius: 58),
        name: p.name.isEmpty ? network : p.name,
        status: status.isNotEmpty ? status : (p.bot ? exploreText(context, 'bot', 'ربات') : ''),
        online: p.presence?.online ?? false,
        verified: p.verified,
        bot: p.bot,
        warning: p.warning,
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpacing.md - 4),
        child: Row(children: [
          if (p.canMessage && widget.userId.isNotEmpty) ProfileAction(key: const ValueKey('profile-message'), icon: Icons.chat_bubble_outline_rounded, label: exploreText(context, 'Message', 'پیام'), onTap: _busy ? null : () => _message(p)),
          if (chat != null && widget.userId.isEmpty)
            ProfileAction(key: const ValueKey('profile-mute'), icon: chat.muted ? Icons.notifications_active_outlined : Icons.notifications_off_outlined, label: chat.muted ? context.l10n.unmuteChat : context.l10n.muteChat, onTap: () => _mute(chat)),
          if (p.inviteLink.isEmpty && p.username.isNotEmpty)
            ProfileAction(key: const ValueKey('profile-copy-handle'), icon: Icons.alternate_email_rounded, label: exploreText(context, 'Copy @name', 'کپی نام'), onTap: () => _copy('@${p.username}')),
        ]),
      ),
      ProfileSection(children: rows),
      if (!p.rich)
        Padding(
          padding: const EdgeInsets.fromLTRB(AppSpacing.lg, AppSpacing.md, AppSpacing.lg, 0),
          child: Text(
            exploreText(context, '$network shares only a name here. Nothing more is known about this person.', '$network فقط نام را می‌دهد. اطلاعات بیشتری در دسترس نیست.'),
            key: const ValueKey('profile-thin'),
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.onSurfaceVariant, fontSize: 12.5),
          ),
        ),
    ];
  }

  Future<void> _copy(String text) async {
    await Clipboard.setData(ClipboardData(text: text));
    _snack(exploreText(context, 'Copied', 'کپی شد'));
  }
}

/// A round picture of a person or chat, with the first letter while it loads or when there is none.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, required this.id, required this.url, this.radius = 58});
  final String name;
  final String id;
  final String? url;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final letter = name.trim().isEmpty ? '?' : String.fromCharCode(name.trim().runes.first).toUpperCase();
    return AppAvatar(letter, color: senderColor(scheme, id), radius: radius, image: url == null ? null : cachedNetworkImage(url!, cacheWidth: (radius * 2 * 3).round()));
  }
}
