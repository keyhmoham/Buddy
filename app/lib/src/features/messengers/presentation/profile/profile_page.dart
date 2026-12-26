import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../data/local_messenger/room_sync.dart' show isLocalChat;
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/app_spacing.dart';
import '../../../../design/widgets/app_menu.dart';
import '../../../../design/widgets/page_app_bar.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../domain/models/gateway_exception.dart';
import '../../../../domain/models/messenger.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../domain/models/messenger_login.dart';
import '../../../../domain/models/messenger_message.dart';
import '../chat_search_screen.dart';
import '../groups/group_info_page.dart';
import '../row_avatar.dart';
import 'profile_widgets.dart';
import 'shared_media.dart';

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

  Future<void> _pin(BridgedChat chat) async {
    try {
      await widget.repo.setChatPrefs(chat.id, pinned: !chat.pinned);
    } on GatewayException catch (e) {
      _snack(e.message);
    }
  }

  /// What can be done besides the three actions under the name; none hides the button.
  Widget? _menu(BuildContext context, BridgedProfile? p) {
    final chat = widget.userId.isEmpty ? _chat : null;
    final handle = p?.username ?? '';
    if (chat == null && handle.isEmpty) return null;
    return Builder(
      builder: (context) => RoundAction(
        key: const ValueKey('profile-menu'),
        icon: AppIcons.more,
        tooltip: MaterialLocalizations.of(context).showMenuTooltip,
        onPressed: () async {
          final picked = await showButtonMenu<String>(context, [
            if (chat != null) menuItem('pin', chat.pinned ? AppIcons.pinFilled : AppIcons.pin, chat.pinned ? context.l10n.unpinChat : context.l10n.pinChat),
            if (handle.isNotEmpty) menuItem('copy', AppIcons.copy, inlineText(context, 'Copy username', 'کپی نام کاربری')),
          ]);
          if (!mounted) return;
          if (picked == 'pin') await _pin(chat!);
          if (picked == 'copy') {
            await Clipboard.setData(ClipboardData(text: '@$handle'));
            if (context.mounted) _snack(context.l10n.copied);
          }
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final p = _profile;
    return Scaffold(
      // The name under the picture is the page's title.
      appBar: PageAppBar(title: const SizedBox.shrink(), actions: [?_menu(context, p)]),
      body: SafeArea(
        child: p == null
            ? Center(
                child: _error.isEmpty
                    ? const CircularProgressIndicator()
                    : Column(mainAxisSize: MainAxisSize.min, children: [
                        Padding(padding: context.insets(const EdgeInsets.all(AppSpacing.lg)), child: Text(_error, textAlign: TextAlign.center)),
                        TextButton(onPressed: _load, child: Text(context.l10n.tryAgain)),
                      ]),
              )
            : RefreshIndicator(onRefresh: _load, child: ListView(padding: EdgeInsets.fromLTRB(context.metrics.gutter, 0, context.metrics.gutter, context.space(AppSpacing.xl)), children: _body(context, p))),
      ),
    );
  }

  List<Widget> _body(BuildContext context, BridgedProfile p) {
    final chat = _chat;
    final network = widget.platform?.name ?? p.platform;
    final url = p.avatar.isEmpty ? null : widget.api.mediaUrlNow(p.avatar);
    final status = presenceText(context, p.presence);
    final rows = profileInfoRows(context, p, openUrl: (u) => unawaited(openProfileUrl(context, u)));
    final own = widget.userId.isEmpty;
    final handle = p.username.isEmpty ? '' : '\u200E@${p.username}';
    final state = status.isNotEmpty ? status : (p.bot ? inlineText(context, 'bot', 'ربات') : '');
    return [
      ProfileHero(
        avatar: ProfileAvatar(name: p.name, id: own ? widget.chatId : widget.userId, url: url, network: p.platform),
        name: p.name.isEmpty ? network : p.name,
        status: [if (handle.isNotEmpty) handle, if (state.isNotEmpty) state].join(' · '),
        online: p.presence?.online ?? false,
        verified: p.verified,
        bot: p.bot,
        warning: p.warning.isEmpty ? '' : warningText(context, p.warning),
      ),
      ProfileActions(children: [
        if (own)
          ProfileAction(key: const ValueKey('profile-message'), icon: AppIcons.chat, label: inlineText(context, 'Message', 'پیام'), onTap: () => Navigator.of(context).pop())
        else if (p.canMessage)
          ProfileAction(key: const ValueKey('profile-message'), icon: AppIcons.chat, label: inlineText(context, 'Message', 'پیام'), onTap: _busy ? null : () => _message(p)),
        if (chat != null && own) ...[
          ProfileAction(key: const ValueKey('profile-search'), icon: AppIcons.search, label: inlineText(context, 'Search', 'جستجو'), onTap: () => _search(chat)),
          ProfileAction(key: const ValueKey('profile-mute'), icon: chat.muted ? AppIcons.bell : AppIcons.bellOff, label: chat.muted ? inlineText(context, 'Unmute', 'صدادار') : inlineText(context, 'Mute', 'بی‌صدا'), onTap: () => _mute(chat)),
        ],
      ]),
      if (chat != null && own) SharedMedia(api: widget.api, chat: chat),
      ProfileSection(title: rows.isEmpty ? '' : inlineText(context, 'About', 'درباره'), children: rows),
      if (!p.rich)
        Padding(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: 4, vertical: 12)),
          child: Text(
            inlineText(context, '$network shares only a name here. Nothing more is known about this person.', '$network فقط نام را می‌دهد. اطلاعات بیشتری در دسترس نیست.'),
            key: const ValueKey('profile-thin'),
            textAlign: TextAlign.center,
            style: AppRow.subtitleStyle(context),
          ),
        ),
    ];
  }

  Future<void> _search(BridgedChat chat) => Navigator.of(context).push<BridgedMessage>(MaterialPageRoute(builder: (_) => ChatSearchScreen(repo: widget.repo, api: widget.api, chatId: chat.id)));
}

/// The picture of a person or chat on its profile, with the first letter while it loads or when there is none.
class ProfileAvatar extends StatelessWidget {
  const ProfileAvatar({super.key, required this.name, required this.id, required this.url, this.network = ''});
  final String name;
  final String id;
  final String? url;
  final String network;

  @override
  Widget build(BuildContext context) => RowAvatar(name: name, url: url, network: network, size: profileAvatarSize);
}
