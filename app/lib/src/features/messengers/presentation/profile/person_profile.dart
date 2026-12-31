import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../data/repositories/messenger_repository.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_members.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../open_chat.dart';
import '../row_avatar.dart';
import 'chat_profile_parts.dart';
import 'person_profile_model.dart';
import 'profile_words.dart';
import 'shared_media.dart';

/// A person of a messenger. Everything shown is something the network answered; the page never fills a gap.
class PersonProfilePage extends StatelessWidget {
  const PersonProfilePage({super.key, required this.repo, required this.api, required this.chatId, this.userId = ''});
  final MessengerRepository repo;
  final MessengerApi api;
  final String chatId;
  final String userId;

  @override
  Widget build(BuildContext context) => ProfilePage<PersonProfileModel>(
    create: () => PersonProfileModel(repo: repo, api: api, chatId: chatId, userId: userId),
    view: _view,
  );

  ProfileView _view(BuildContext context, PersonProfileModel model) {
    final p = model.profile!;
    final chat = model.ownChat ? model.chat : null;
    final network = model.platform?.name ?? p.platform;
    final seen = presenceText(context, p.presence);
    return ProfileView(
      avatar: model.ringed(
        RowAvatar(
          name: p.name,
          url: p.avatar.isEmpty ? null : api.mediaUrl(p.avatar),
          network: p.platform,
          size: profileAvatarSize,
        ),
      ),
      name: p.name.isEmpty ? network : p.name,
      status: [
        if (p.username.isNotEmpty) atName(p.username),
        if (seen.isNotEmpty) seen else if (p.bot) inlineText(context, 'bot', 'ربات'),
      ].join(' · '),
      online: p.presence?.online ?? false,
      verified: p.verified,
      bot: p.bot,
      warning: p.warning.isEmpty ? '' : warningText(context, p.warning),
      actions: [
        if (model.ownChat || p.canMessage)
          ProfileCommands.message(context, model.busy ? null : () => _message(context, model)),
        if (chat != null) ...[model.searchCommand(context), model.muteCommand(context)],
      ],
      menu: [
        if (chat != null) model.pinCommand(context),
        if (p.username.isNotEmpty) ProfileCommands.copyName(context, p.username),
      ],
      modules: [
        ...model.keptStories,
        if (chat != null) ProfileModule(ProfilePlace.media, SharedMedia(api: api, chat: chat)),
        ...model.about(context),
        if (!p.rich)
          ProfileModule(
            ProfilePlace.note,
            ProfileNote(
              inlineText(
                context,
                '$network shares only a name here. Nothing more is known about this person.',
                '$network فقط نام را می‌دهد. اطلاعات بیشتری در دسترس نیست.',
              ),
              key: const ValueKey('profile-thin'),
            ),
          ),
      ],
    );
  }

  Future<void> _message(BuildContext context, PersonProfileModel model) async {
    final pages = Navigator.of(context);
    // Its chat is the page below.
    if (model.ownChat) return pages.pop();
    var made = '';
    final ok = await context.change(model, () async {
      made = await model.openChat();
      return null;
    });
    if (!ok || !context.mounted) return;
    pages.pop();
    if (made == chatId || !pages.mounted) return;
    try {
      await openMessengerChat(pages.context, repo, made);
    } catch (e) {
      if (pages.mounted) pages.context.showMessage(errorText(e));
    }
  }
}
