import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/brand/brand.dart';
import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/repositories/agent_overlay_repository.dart';
import '../../../data/repositories/messenger_repository.dart';
import '../../../data/services/messenger_api.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_menu.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/settings_kit.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_login.dart';
import '../data/agents_outside.dart';
import 'ai_messengers_section.dart';
import 'login_flow_sheet.dart';
import 'network_tile.dart';
import 'platform_traits.dart';

/// Which messengers are connected, and how to connect more. The list is the
/// gateway's, so a network the server does not run is not offered, and one it
/// cannot run says why. The chats of these accounts are not here: they are in
/// the Chats tab, among everything else.
class MessengersPanel extends StatefulWidget {
  const MessengersPanel({super.key, required this.repo, required this.api, this.agents, this.onOpenChat, this.addKey});
  final MessengerRepository repo;
  final MessengerApi api;
  final AgentApi? agents;

  /// Opens a chat of the person's (the AI assistants' sheets open theirs this way).
  final OpenBridgedChat? onOpenChat;

  /// Put on the list of messengers to add, so the page's plus can go there.
  final Key? addKey;

  @override
  State<MessengersPanel> createState() => _MessengersPanelState();
}

class _MessengersPanelState extends State<MessengersPanel> {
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
    // A gateway that was down a moment ago may be up now: ask again whenever this opens.
    if (widget.repo.available != true) await widget.repo.init();
    if (widget.repo.available == true) await widget.repo.refreshPlatforms();
  }

  Future<void> _connect(MessengerPlatform p, {bool local = false}) async {
    final ok = await showLoginFlow(context, widget.api, p, local: local);
    if (ok) {
      await widget.repo.refreshPlatforms();
      await widget.repo.refreshChats();
    }
  }

  Future<void> _disconnect(MessengerPlatform p, MessengerLogin l) async {
    final sure = await askFirst(
      context,
      title: context.l10n.disconnect(l.label),
      text: context.l10n.itsChatsStopAppearingInYour(p.name, p.name),
      action: context.l10n.disconnect2,
      danger: true,
    );
    if (!sure || !mounted) return;
    try {
      await widget.api.logout(p.id, l.id);
      await widget.repo.refreshPlatforms();
      await widget.repo.refreshChats();
    } on GatewayException catch (e) {
      if (mounted) context.showMessage(e.message);
    }
  }

  Future<void> _setAgentsOutside(MessengerPlatform p, MessengerLogin l, {required bool on}) async {
    if (on) {
      final sure = await askFirst(
        context,
        title: inlineText(context, 'Agents in the ${p.name} app', 'عامل‌ها در برنامه‌ی ${p.name}'),
        text: inlineText(
          context,
          'Write @ and an agent’s name in the ${p.name} app, and it answers in that chat, where everyone can read it. '
              'The account then stays connected all the time, which can raise the risk of ${p.name} restricting it.',
          'در برنامه‌ی ${p.name} علامت @ و نام یک عامل را بنویسید تا در همان گفتگو پاسخ دهد؛ همه‌ی افراد گفتگو پاسخ را می‌بینند. '
              'حساب شما همیشه متصل می‌ماند و این کار احتمال محدود شدن آن از طرف ${p.name} را بیشتر می‌کند.',
        ),
        action: inlineText(context, 'Turn on', 'فعال کردن'),
      );
      if (!sure || !mounted) return;
    }
    try {
      await setAgentsOutside(widget.api, widget.repo, p.id, l.id, on: on);
    } on GatewayException catch (e) {
      if (mounted) context.showMessage(e.message);
    }
  }

  /// One account of the person's: how it stands, and what can be done about it.
  Widget _account(MessengerPlatform p, MessengerLogin l, {required bool local}) {
    final again = l.needsAttention && (local || p.canLogin);
    final agents = l.agentsOutside;
    return Builder(
      builder: (context) {
        Future<void> menu(BuildContext anchor) async {
          final v = await showButtonMenu<String>(anchor, [
            if (again) menuItem('reconnect', AppIcons.logIn, context.l10n.signInAgain),
            if (agents != null)
              menuItem(
                'agents',
                AppIcons.bot,
                agents
                    ? inlineText(context, 'Turn off agents in the ${p.name} app', 'غیرفعال کردن عامل‌ها در ${p.name}')
                    : inlineText(context, 'Turn on agents in the ${p.name} app', 'فعال کردن عامل‌ها در ${p.name}'),
              ),
            menuItem('disconnect', AppIcons.unlink, context.l10n.disconnect2, danger: true),
          ]);
          if (v == 'disconnect') await _disconnect(p, l);
          if (v == 'reconnect') await _connect(p, local: local);
          if (v == 'agents') await _setAgentsOutside(p, l, on: agents != true);
        }

        return NetworkTile(
          key: ValueKey('${local ? 'device-' : ''}login-${p.id}-${l.id}'),
          network: p.id,
          title: p.name,
          state: l.needsAttention ? inlineText(context, 'Sign in again', 'ورود دوباره لازم است') : loginStateLabel(l),
          alert: l.needsAttention,
          subtitle: local && l.needsAttention && p.error.isNotEmpty
              ? p.error
              : [
                  if (l.label != p.name) l.label,
                  if (agents == true)
                    inlineText(context, 'agents answer in its app', 'عامل‌ها در برنامه‌ی آن پاسخ می‌دهند'),
                ].join(' · '),
          onTap: () => unawaited(menu(context)),
          trailing: again
              ? RowButton(
                  label: inlineText(context, 'Sign in', 'ورود'),
                  onPressed: () => unawaited(_connect(p, local: local)),
                )
              : Builder(
                  builder: (context) => RoundAction(
                    icon: AppIcons.moreHorizontal,
                    iconSize: 20,
                    tooltip: context.l10n.account,
                    onPressed: () => unawaited(menu(context)),
                  ),
                ),
        );
      },
    );
  }

  Widget _offer(MessengerPlatform p, {required bool local}) => NetworkTile(
    key: ValueKey('${local ? 'device-' : ''}connect-${p.id}'),
    network: p.id,
    title: p.name,
    subtitle: !local && p.support == 'experimental' && p.reason.isNotEmpty
        ? p.reason
        : PlatformTraits.of(p.id).connectHint,
    onTap: () => _connect(p, local: local),
    trailing: RowButton(
      label: p.logins.isEmpty ? context.l10n.connect : context.l10n.add2,
      onPressed: () => _connect(p, local: local),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final repo = widget.repo;
    if (repo.available == null) return const SettingsLoading();
    if (repo.available == false) {
      return SettingsCard(
        caption: context.l10n.messengers,
        child: Column(
          children: [
            SettingsEmpty(
              icon: AppIcons.cloudOff,
              title: context.l10n.messengersAreNotAvailable,
              message: context.l10n.messengersAreOffOnThisNode(Brand.shown),
            ),
            FilledButton.tonal(
              key: const ValueKey('retry-messengers'),
              onPressed: _load,
              child: Text(context.l10n.tryAgain),
            ),
          ],
        ),
      );
    }
    final connected = [
      for (final p in repo.platforms)
        if (p.logins.isNotEmpty) p,
    ];
    final connectable = [
      for (final p in repo.platforms)
        if (p.isUp && p.flows.isNotEmpty) p,
    ];
    final unavailable = [
      for (final p in repo.platforms)
        if (!p.isUp || p.flows.isEmpty) p,
    ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (connected.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.yourAccounts,
            children: [
              for (final p in connected)
                for (final l in p.logins) _account(p, l, local: p.onDevice),
            ],
          ),
        SettingsGroup(
          key: widget.addKey,
          caption: context.l10n.add2,
          footer: connected.isEmpty
              ? context.l10n.onceConnectedAMessengerSChats
              : inlineText(
                  context,
                  'Disconnecting deletes nothing from the messenger.',
                  'قطع اتصال چیزی را از پیام‌رسان حذف نمی‌کند.',
                ),
          children: [
            if (connectable.isEmpty)
              SettingsEmpty(
                icon: AppIcons.messagesSquare,
                title: context.l10n.nothingToConnectYet,
                message: context.l10n.noMessengerIsTurnedOnOn,
              )
            else
              for (final p in connectable) _offer(p, local: false),
          ],
        ),
        AiMessengersGroup(repo: repo, api: widget.api, onOpenChat: widget.onOpenChat),
        if (repo.devicePlatforms.isNotEmpty) ..._deviceSections(context),
        if (unavailable.isNotEmpty)
          SettingsGroup(
            caption: context.l10n.notAvailableHere,
            children: [
              for (final p in unavailable)
                NetworkTile(
                  key: ValueKey('unavailable-${p.id}'),
                  network: p.id,
                  title: p.name,
                  subtitle: _whyNot(p),
                  dimmed: true,
                ),
            ],
          ),
      ],
    );
  }

  /// Networks whose client runs on this device: the session stays in this device's secure storage and the messages go
  /// between this device and the network, not through the node. Nothing runs while the app is closed.
  List<Widget> _deviceSections(BuildContext context) {
    final platforms = widget.repo.devicePlatforms;
    final accounts = [
      for (final p in platforms)
        for (final l in p.logins) (p, l),
    ];
    return [
      if (accounts.isNotEmpty)
        SettingsGroup(
          caption: context.l10n.onThisDevice,
          children: [for (final (p, l) in accounts) _account(p, l, local: true)],
        ),
      SettingsGroup(
        caption: context.l10n.connectOnThisDevice,
        footer: context.l10n.onDeviceFooter(Brand.shown),
        children: [
          for (final p in platforms)
            if (p.flows.isNotEmpty) _offer(p, local: true),
        ],
      ),
    ];
  }

  static String _whyNot(MessengerPlatform p) {
    if (p.state == 'unsupported') return p.reason;
    if (p.state == 'disabled') {
      final needs = p.requires.isEmpty ? '' : appL10n.needs(p.requires.join(', '));
      return appL10n.notTurnedOnOnThisServer(needs);
    }
    if (p.state == 'down') return appL10n.notRespondingRightNow;
    return p.error.isEmpty ? appL10n.notAvailable : p.error;
  }
}

/// The plus of the Messengers page: it goes to the list of messengers to add.
Widget goToAddMessenger(BuildContext context, GlobalKey add) => RoundAction(
  icon: AppIcons.plus,
  primary: true,
  tooltip: context.l10n.addAMessenger,
  onPressed: () {
    final list = add.currentContext;
    if (list != null) {
      unawaited(
        Scrollable.ensureVisible(list, duration: const Duration(milliseconds: 280), curve: Curves.easeOutCubic),
      );
    }
  },
);
