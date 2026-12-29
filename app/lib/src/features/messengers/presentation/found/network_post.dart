import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../design/theme/style_context.dart';
import '../../../../domain/models/found_at.dart';
import '../reels/reels_page.dart';
import 'found_actions.dart';
import 'found_bar.dart';
import 'found_comments.dart';
import 'found_list.dart';
import 'found_post.dart';
import 'picture_post.dart';

/// A post of any network in a list of posts: its picture first where the network is all pictures, else its words. A list
/// that shows posts of networks draws them with this and does not ask which network it is.
class NetworkPost extends StatelessWidget {
  const NetworkPost({super.key, required this.found, required this.actions});
  final FoundAt found;
  final FoundActions actions;

  @override
  Widget build(BuildContext context) => isPicturePost(found)
      ? Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: PicturePost(
            found: found,
            actions: actions,
            onComments: () => unawaited(showPostTalk(context, found, actions)),
            onVideo: () => unawaited(openReels(context, actions, start: found)),
          ),
        )
      : ListenableBuilder(
          listenable: actions.search.deeds,
          builder: (context, _) => FoundBox(
            child: FoundPostView(
              post: found.hit,
              api: actions.search.repo.api,
              onOpen: (f) => unawaited(actions.open(context, FoundAt(found.source, f))),
              onLink: (url) => unawaited(actions.link(context, url)),
              bar: (post) => FoundPostBar(found: FoundAt(found.source, post), actions: actions, onReplied: (_) {}),
            ),
          ),
        );
}
