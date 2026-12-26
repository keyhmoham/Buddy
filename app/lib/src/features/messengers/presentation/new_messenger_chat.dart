import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../domain/models/chat_summary.dart';
import '../../../domain/models/gateway_exception.dart';
import '../../../domain/models/messenger_login.dart';
import '../../../shared/app_dependencies.dart';
import 'bridged_summary.dart';
import 'platform_traits.dart';

/// Starts a chat on a connected messenger: which messenger and account, and who.
/// Returns the new chat as a row of the Chats list, or null when it was not made.
Future<ChatSummary?> promptNewMessengerChat(BuildContext context, AppDependencies deps) async {
  final repo = deps.messengers;
  final api = deps.messengerApi;
  if (repo == null || api == null) return null;
  await repo.refreshPlatforms();
  if (!context.mounted) return null;
  final options = [for (final p in repo.platforms) if (p.startChat.supported && p.logins.isNotEmpty) p];
  if (options.isEmpty) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.noneOfYourConnectedMessengersCan)));
    return null;
  }
  final pick = await showNewMessengerChatForm(context, options);
  if (pick == null || !context.mounted) return null;
  return startNetworkChat(context, deps, pick);
}

/// Starts (or finds) the chat with [pick] on its network and gives it as a row of the Chats list.
Future<ChatSummary?> startNetworkChat(BuildContext context, AppDependencies deps, NewChatPick pick) async {
  final repo = deps.messengers;
  final api = deps.messengerApi;
  if (repo == null || api == null) return null;
  try {
    final id = await api.startDm(pick.platform.id, pick.login, pick.who);
    await repo.refreshChats();
    final chat = repo.chat(id);
    if (chat == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(context.l10n.theChatWasMadeItWill)));
      }
      return null;
    }
    return summaryOfBridged(chat, imageUrl: api.mediaUrlNow(chat.avatar) ?? '');
  } on GatewayException catch (e) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.message)));
    return null;
  }
}

/// The form, in the app's own sheet (a dialog on wide screens).
Future<NewChatPick?> showNewMessengerChatForm(BuildContext context, List<MessengerPlatform> platforms) =>
    showAppForm<NewChatPick>(context, NewMessengerChatForm(platforms: platforms));

class NewChatPick {
  const NewChatPick(this.platform, this.login, this.who);
  final MessengerPlatform platform;
  final String login;
  final String who;
}

/// The form of [promptNewMessengerChat], in the app's own form frame.
class NewMessengerChatForm extends StatefulWidget {
  const NewMessengerChatForm({super.key, required this.platforms});
  final List<MessengerPlatform> platforms;

  @override
  State<NewMessengerChatForm> createState() => _NewMessengerChatFormState();
}

class _NewMessengerChatFormState extends State<NewMessengerChatForm> {
  late MessengerPlatform _platform = widget.platforms.first;
  late String _login = _platform.logins.first.id;
  final _who = TextEditingController();

  @override
  void initState() {
    super.initState();
    _who.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _who.dispose();
    super.dispose();
  }

  void _submit() {
    final who = _who.text.trim();
    if (who.isEmpty) return;
    Navigator.pop(context, NewChatPick(_platform, _login, who));
  }

  @override
  Widget build(BuildContext context) {
    final info = _platform.startChat;
    return AppFormFrame(
      icon: AppIcons.chat,
      title: context.l10n.newMessengerChat,
      subtitle: context.l10n.messageSomeoneOnOneOfYour,
      submit: context.l10n.startChat,
      onSubmit: _who.text.trim().isEmpty ? null : _submit,
      children: [
        if (widget.platforms.length > 1)
          AppChoiceField<String>(
            label: context.l10n.messenger,
            value: _platform.id,
            choices: [for (final p in widget.platforms) AppChoice(p.id, p.name)],
            onChanged: (v) => setState(() {
              _platform = widget.platforms.firstWhere((p) => p.id == v);
              _login = _platform.logins.first.id;
            }),
          ),
        if (_platform.logins.length > 1)
          AppChoiceField<String>(
            label: context.l10n.account,
            value: _login,
            choices: [for (final l in _platform.logins) AppChoice(l.id, l.label)],
            onChanged: (v) => setState(() => _login = v),
          ),
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          AppFieldLabel(info.hint.isEmpty ? context.l10n.who : info.hint),
          TextField(
            key: const ValueKey('new-chat-who'),
            controller: _who,
            autofocus: true,
            keyboardType: PlatformTraits.of(_platform.id).identifierKeyboard,
            textInputAction: TextInputAction.done,
            onSubmitted: (_) => _submit(),
            decoration: InputDecoration(hintText: info.example),
          ),
        ]),
      ],
    );
  }
}
