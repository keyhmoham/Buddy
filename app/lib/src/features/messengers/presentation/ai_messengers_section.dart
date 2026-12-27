import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/utils/context_extensions.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger.dart';
import '../../../domain/models/messenger_login.dart';
import 'ai_messengers.dart';
import 'login_flow_sheet.dart';
import 'network_mark.dart';
import 'network_tile.dart';
import 'platform_traits.dart';

/// Opens one of the person's chats (the host knows how: a page on phones, a panel on wide screens).
typedef OpenBridgedChat = FutureOr<void> Function(BridgedChat chat);

/// How an assistant stands for this person, read from the repository: whether the network
/// it is reached through is connected, and which chats are its own.
class AiStanding {
  AiStanding(this.ai, MessengerRepository repo)
    : cloud = _find(repo.platforms, ai.route),
      device = _find(repo.devicePlatforms, ai.route),
      chats = ai.chatsIn(repo.chats);

  final AiMessenger ai;
  final MessengerPlatform? cloud;
  final MessengerPlatform? device;
  final List<BridgedChat> chats;

  static MessengerPlatform? _find(List<MessengerPlatform> all, String id) {
    for (final p in all) {
      if (p.id == id) return p;
    }
    return null;
  }

  /// The platform an account of this route is connected on, if any.
  MessengerPlatform? get connectedOn {
    for (final p in [cloud, device]) {
      if (p != null && p.logins.isNotEmpty) return p;
    }
    return null;
  }

  bool get connected => connectedOn != null;

  /// Can be connected on the node (cloud mode).
  bool get canConnectCloud => cloud != null && cloud!.canLogin;

  /// Can be connected on this device (local plugin).
  bool get canConnectDevice => device != null && device!.flows.isNotEmpty;

  bool get available => connected || canConnectCloud || canConnectDevice;

  /// Whether the network lets this app start a chat by name (Slack and WhatsApp do; claude.ai
  /// has its own "New conversation" chat instead).
  bool get canStartChat =>
      !ai.anyChatOfRoute && (connectedOn?.startChat.supported ?? false);

  BridgedChat? get chat => chats.isEmpty ? null : chats.first;
}

/// What the sheet asks the host to do.
enum AiAction { connectCloud, connectDevice, open, start }

/// The list of assistants in the Messengers screen: a brand badge, a line on what each is
/// and whether it is connected. Tapping one opens its sheet.
class AiMessengersGroup extends StatelessWidget {
  const AiMessengersGroup({
    super.key,
    required this.repo,
    required this.api,
    this.onOpenChat,
  });
  final MessengerRepository repo;
  final MessengerApi api;
  final OpenBridgedChat? onOpenChat;

  @override
  Widget build(BuildContext context) {
    final copy = AiCopy.of(Localizations.localeOf(context).languageCode);
    final code = Localizations.localeOf(context).languageCode;
    return SettingsGroup(
      caption: copy.sectionCaption,
      footer: copy.sectionFooter,
      children: [
        for (final ai in aiMessengers)
          Builder(
            builder: (context) {
              final s = AiStanding(ai, repo);
              return NetworkTile(
                key: ValueKey('ai-${ai.id}'),
                network: ai.id,
                title: ai.name,
                subtitle: ai.words(code).tagline,
                state: s.connected ? copy.connected : (s.available ? '' : copy.unavailable),
                alert: !s.connected && !s.available,
                onTap: () => unawaited(
                  showAiMessenger(
                    context,
                    ai: ai,
                    repo: repo,
                    api: api,
                    onOpenChat: onOpenChat,
                  ),
                ),
                trailing: const RowArrow(),
              );
            },
          ),
      ],
    );
  }
}

class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.standing, required this.copy});
  final AiStanding standing;
  final AiCopy copy;

  @override
  Widget build(BuildContext context) {
    final (label, color) = standing.connected
        ? (copy.connected, AppColors.successOf(context))
        : standing.available
        ? (copy.notConnected, Theme.of(context).colorScheme.onSurfaceVariant)
        : (copy.unavailable, AppColors.warningOf(context));
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 7,
          height: 7,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        SizedBox(width: context.space(6)),
        Flexible(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: context.text.small,
              fontWeight: context.weight(600),
              color: color,
            ),
          ),
        ),
      ],
    );
  }
}

/// Shows an assistant's sheet and does what the person picks. After a connect the sheet
/// opens again, because the next step (its chat) is now the one to take.
Future<void> showAiMessenger(
  BuildContext context, {
  required AiMessenger ai,
  required MessengerRepository repo,
  required MessengerApi api,
  OpenBridgedChat? onOpenChat,
}) async {
  for (var again = true; again;) {
    if (!context.mounted) return;
    again = false;
    final action = await showAppForm<AiAction>(
      context,
      AiMessengerSheet(ai: ai, repo: repo),
    );
    if (action == null || !context.mounted) return;
    final s = AiStanding(ai, repo);
    switch (action) {
      case AiAction.connectCloud:
      case AiAction.connectDevice:
        final p = action == AiAction.connectDevice ? s.device : s.cloud;
        if (p == null) return;
        final ok = await showLoginFlow(
          context,
          api,
          p,
          local: action == AiAction.connectDevice,
        );
        if (ok) {
          await repo.refreshPlatforms();
          await repo.refreshChats();
          again = true;
        }
      case AiAction.open:
        final chat = s.chat;
        if (chat != null) await onOpenChat?.call(chat);
      case AiAction.start:
        final p = s.connectedOn;
        if (p == null) return;
        try {
          final id = await api.startDm(p.id, p.logins.first.id, ai.name);
          await repo.refreshChats();
          final chat = repo.chat(id);
          if (chat != null) await onOpenChat?.call(chat);
        } on GatewayException catch (e) {
          if (context.mounted) {
            context.showMessage(e.message);
          }
        }
    }
  }
}

/// The sheet for one assistant: who it is, the route it goes through, how to connect in
/// order, what it cannot do, and one button for the next step.
class AiMessengerSheet extends StatefulWidget {
  const AiMessengerSheet({super.key, required this.ai, required this.repo});
  final AiMessenger ai;
  final MessengerRepository repo;

  @override
  State<AiMessengerSheet> createState() => _AiMessengerSheetState();
}

class _AiMessengerSheetState extends State<AiMessengerSheet> {
  @override
  void initState() {
    super.initState();
    widget.repo.addListener(_changed);
  }

  @override
  void dispose() {
    widget.repo.removeListener(_changed);
    super.dispose();
  }

  void _changed() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final ai = widget.ai;
    final code = Localizations.localeOf(context).languageCode;
    final words = ai.words(code);
    final copy = AiCopy.of(code);
    final s = AiStanding(ai, widget.repo);
    final route = networkName(ai.route);
    final scheme = Theme.of(context).colorScheme;

    // The one button: the next step for this person.
    final String submit;
    final VoidCallback? onSubmit;
    if (s.chat != null) {
      submit = words.openLabel;
      onSubmit = () => Navigator.pop(context, AiAction.open);
    } else if (s.connected) {
      submit = s.canStartChat ? copy.startChat(ai.name) : words.openLabel;
      onSubmit = s.canStartChat
          ? () => Navigator.pop(context, AiAction.start)
          : null;
    } else if (s.canConnectDevice && !s.canConnectCloud) {
      submit = copy.connectOnDevice(route);
      onSubmit = () => Navigator.pop(context, AiAction.connectDevice);
    } else {
      submit = copy.connectVia(route);
      onSubmit = s.canConnectCloud
          ? () => Navigator.pop(context, AiAction.connectCloud)
          : null;
    }

    return AppFormFrame(
      icon: AppIcons.spark,
      title: ai.name,
      subtitle: '${words.routeName}. ${words.tagline}.',
      submit: submit,
      onSubmit: onSubmit,
      children: [
        Row(
          children: [
            PlatformBadge(platform: ai.id, size: 36),
            SizedBox(width: context.space(AppSpacing.sm)),
            Expanded(
              child: _StatusLine(standing: s, copy: copy),
            ),
          ],
        ),
        _Numbered(title: copy.howItConnects, items: words.steps),
        _Bulleted(
          title: copy.limitsAndRisks,
          items: words.limits,
          color: AppColors.warningOf(context),
        ),
        if (s.connected && s.chat == null && !s.canStartChat)
          Text(
            copy.noChatYet,
            style: TextStyle(
              fontSize: context.text.label,
              height: 1.4,
              color: scheme.onSurfaceVariant,
            ),
          ),
        if (!s.available)
          Text(
            copy.notOnThisServer(route),
            style: TextStyle(
              fontSize: context.text.label,
              height: 1.4,
              color: AppColors.warningOf(context),
            ),
          ),
        if (!s.connected && s.canConnectCloud && s.canConnectDevice)
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: TextButton(
              key: const ValueKey('ai-connect-device'),
              onPressed: () => Navigator.pop(context, AiAction.connectDevice),
              child: Text(copy.alsoOnDevice),
            ),
          ),
      ],
    );
  }
}

class _Numbered extends StatelessWidget {
  const _Numbered({required this.title, required this.items});
  final String title;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
        ),
        SizedBox(height: context.space(8)),
        for (var i = 0; i < items.length; i++)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  width: 22,
                  height: 22,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: scheme.primaryContainer,
                    shape: BoxShape.circle,
                  ),
                  child: Text(
                    '${i + 1}',
                    style: TextStyle(
                      fontSize: context.text.small,
                      fontWeight: context.weight(700),
                      color: scheme.onPrimaryContainer,
                    ),
                  ),
                ),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: Text(
                    items[i],
                    style: TextStyle(fontSize: context.text.label, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}

class _Bulleted extends StatelessWidget {
  const _Bulleted({
    required this.title,
    required this.items,
    required this.color,
  });
  final String title;
  final List<String> items;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
        ),
        SizedBox(height: context.space(8)),
        for (final t in items)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 8)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: context.insets(const EdgeInsets.only(top: 3)),
                  child: Icon(
                    AppIcons.warning,
                    size: context.iconSize(16),
                    color: color,
                  ),
                ),
                SizedBox(width: context.space(10)),
                Expanded(
                  child: Text(
                    t,
                    style: TextStyle(fontSize: context.text.label, height: 1.4),
                  ),
                ),
              ],
            ),
          ),
      ],
    );
  }
}
