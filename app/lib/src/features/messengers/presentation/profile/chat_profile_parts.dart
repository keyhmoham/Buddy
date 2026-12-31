import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../shared/navigation/app_paths.dart';
import '../../../../shared/navigation/app_routes.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../found/found_actions.dart';
import '../found/place_actions.dart';
import 'chat_profile_model.dart';
import 'profile_words.dart';

/// What the profiles of a messenger offer about their chat, and how they show
/// what the network told.
extension ChatProfileParts on ChatProfileModel {
  /// Searches the chat's messages.
  ProfileCommand searchCommand(BuildContext context) =>
      ProfileCommands.search(context, () => unawaited(_search(context)));

  Future<void> _search(BuildContext context) async {
    final chosen = await AppRoutes.current.open(context, AppPaths.chatSearch(chat!.platform, chatId));
    // The chat below went to the message that was chosen.
    if (chosen != null && context.mounted) Navigator.of(context).pop();
  }

  ProfileCommand muteCommand(BuildContext context) {
    final muted = chat?.muted ?? false;
    return ProfileCommands.mute(context, muted: muted, onTap: () => context.change(this, () => mute(!muted)));
  }

  ProfileCommand pinCommand(BuildContext context) {
    final pinned = chat?.pinned ?? false;
    return ProfileCommands.pin(context, pinned: pinned, onTap: () => context.change(this, () => pin(!pinned)));
  }

  /// [picture] with the ring of today's stories, where there are some.
  Widget ringed(Widget picture) => stories.today == null
      ? picture
      : _withActions((actions) => stories.around(picture, actions: actions), none: picture);

  /// The stories that stay.
  List<ProfileModule> get keptStories => [
    if (stories.kept.isNotEmpty)
      ProfileModule(ProfilePlace.stories, _withActions((actions) => stories.keptRow(actions), none: const SizedBox())),
  ];

  static Widget _withActions(Widget Function(FoundActions actions) build, {required Widget none}) => Consumer(
    builder: (_, ref, _) {
      final actions = ref.watch(placeActionsProvider);
      return actions == null ? none : build(actions);
    },
  );

  /// What the network told, or nothing where it told nothing.
  List<ProfileModule> about(BuildContext context) {
    final rows = profileInfoRows(context, profile!, openUrl: (url) => unawaited(openProfileUrl(context, url)));
    return [
      if (rows.isNotEmpty)
        ProfileModule(
          ProfilePlace.about,
          ProfileSection(title: inlineText(context, 'About', 'درباره'), children: rows),
        ),
    ];
  }
}

Future<void> openProfileUrl(BuildContext context, String url) async {
  final u = Uri.tryParse(url);
  if (u == null || !(u.scheme == 'https' || u.scheme == 'http')) return;
  try {
    await launchUrl(u, mode: LaunchMode.externalApplication);
  } catch (_) {
    if (context.mounted) context.showMessage(context.l10n.couldNotOpenThatLink);
  }
}
