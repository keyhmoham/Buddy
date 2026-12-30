import 'dart:async';

import 'package:flutter/material.dart';

import '../../../../core/l10n/inline_text.dart';
import '../../../../core/utils/text_direction.dart';
import '../../../../design/theme/shapes.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/tokens/theme_surface.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../data/found_reads.dart';
import '../chat/message_text.dart';
import 'found_actions.dart';
import 'found_post.dart';
import 'found_tile.dart';
import 'network_results.dart';
import 'picture_post.dart';

/// What the lists of a found page are called.
String foundTabLabel(BuildContext context, String t) => switch (t) {
  'posts' => inlineText(context, 'Posts', 'پست‌ها'),
  'replies' => inlineText(context, 'Replies', 'پاسخ‌ها'),
  'reels' => inlineText(context, 'Reels', 'ریلز'),
  'tagged' => inlineText(context, 'Tagged', 'برچسب‌خورده'),
  'saved' => inlineText(context, 'Saved', 'ذخیره‌شده'),
  'media' => inlineText(context, 'Media', 'رسانه'),
  'videos' => inlineText(context, 'Videos', 'ویدیو'),
  'feeds' => inlineText(context, 'Feeds', 'فیدها'),
  'packs' => inlineText(context, 'Starter packs', 'بسته‌های آغازین'),
  'people' => inlineText(context, 'People', 'افراد'),
  'top' => inlineText(context, 'Top', 'برترین'),
  'latest' => inlineText(context, 'Latest', 'تازه‌ترین'),
  'channels' => inlineText(context, 'Channels', 'کانال‌ها'),
  'threads' => inlineText(context, 'Threads', 'رشته‌ها'),
  _ => t,
};

/// What a count of a found page counts; null for one Tooti has no word for.
String? foundFactLabel(BuildContext context, String key) => switch (key) {
  'followers' => inlineText(context, 'followers', 'دنبال‌کننده'),
  'following' => inlineText(context, 'following', 'دنبال‌شده'),
  'posts' => inlineText(context, 'posts', 'پست'),
  'likes' => inlineText(context, 'likes', 'پسند'),
  'members' => inlineText(context, 'members', 'عضو'),
  'online' => inlineText(context, 'online', 'آنلاین'),
  'servers' => inlineText(context, 'servers', 'سرور'),
  'used' => inlineText(context, 'joined with it', 'نفر با آن پیوسته‌اند'),
  _ => null,
};

String foundLinkLabel(BuildContext context, String l) => switch (l) {
  'Terms of service' => inlineText(context, l, 'شرایط استفاده'),
  'Privacy policy' => inlineText(context, l, 'حریم خصوصی'),
  _ => l,
};

/// What a list of [found]'s page holds: posts and people in boxes, or, where a network is all pictures, those side by side.
class FoundItems extends StatelessWidget {
  const FoundItems({super.key, required this.found, required this.state, required this.actions, this.bar});
  final FoundAt found;
  final FoundPageState state;
  final FoundActions actions;

  /// What can be done with a post of the list.
  final Widget Function(Found post)? bar;

  @override
  Widget build(BuildContext context) {
    final deeds = actions.search.deeds, api = actions.search.repo.api;
    final hits = [
      for (final h in state.list.hits)
        if (FoundAt(found.source, h) case final f when !deeds.gone(f)) f,
    ];
    void open(Found f) => unawaited(actions.open(context, FoundAt(found.source, f)));
    if (hits.isNotEmpty && hits.every(isPicturePost)) {
      return SliverLayoutBuilder(
        builder: (context, box) => SliverGrid.builder(
          gridDelegate: foundGrid(box.crossAxisExtent),
          itemCount: hits.length,
          itemBuilder: (context, i) => FoundTile(found: hits[i], api: api, onTap: () => open(hits[i].hit)),
        ),
      );
    }
    return SliverList.builder(
      itemCount: hits.length,
      itemBuilder: (context, i) {
        final f = hits[i].hit;
        final box = FoundBox(
          child: f.message != null
              ? FoundPostView(
                  post: f,
                  api: api,
                  onOpen: open,
                  onLink: (url) => unawaited(actions.link(context, url)),
                  bar: bar,
                )
              : FoundRow(found: hits[i], actions: actions, query: '', onTap: () => open(f)),
        );
        if (f.depth == 0) return box;
        // An answer to an answer stands in from the edge, along a line.
        return Padding(
          padding: EdgeInsetsDirectional.only(start: 14.0 * f.depth),
          child: DecoratedBox(
            decoration: BoxDecoration(
              border: BorderDirectional(
                start: BorderSide(width: 2, color: Theme.of(context).colorScheme.outlineVariant),
              ),
            ),
            child: Padding(padding: context.insetsDirectional(const EdgeInsetsDirectional.only(start: 8)), child: box),
          ),
        );
      },
    );
  }
}

/// The end of a found page's list: more is on its way, it failed, or there is nothing.
class FoundFoot extends StatelessWidget {
  const FoundFoot(this.state, {super.key, required this.onRetry, this.isPost = false});
  final FoundPageState state;
  final Future<void> Function() onRetry;

  /// The list is what people answered to a post.
  final bool isPost;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l = state.list;
    final error = state.error.isNotEmpty ? state.error : l.error;
    if (error.isNotEmpty) {
      return Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 28)),
        child: Column(
          children: [
            Icon(AppIcons.cloudOff, color: scheme.onSurfaceVariant),
            SizedBox(height: context.space(8)),
            Text(error, textAlign: TextAlign.center),
            TextButton(onPressed: () => unawaited(onRetry()), child: Text(inlineText(context, 'Try again', 'دوباره'))),
          ],
        ),
      );
    }
    if (state.page == null || l.loading) {
      return Padding(
        padding: context.insets(const EdgeInsets.all(28)),
        child: const Center(child: SizedBox.square(dimension: 24, child: CircularProgressIndicator(strokeWidth: 2.4))),
      );
    }
    if (l.hits.isEmpty && l.asked && state.tab.isNotEmpty) {
      return Padding(
        padding: context.insets(const EdgeInsets.symmetric(vertical: 32)),
        child: Text(
          isPost
              ? inlineText(context, 'No replies yet.', 'هنوز پاسخی نیست.')
              : inlineText(context, 'Nothing here yet.', 'هنوز چیزی اینجا نیست.'),
          textAlign: TextAlign.center,
          style: TextStyle(color: scheme.onSurfaceVariant),
        ),
      );
    }
    return const SizedBox.shrink();
  }
}

/// What someone or something says of itself, with its links; a long one is cut until it is asked for.
class FoundWords extends StatefulWidget {
  const FoundWords(this.text, {super.key, required this.onLink});
  final String text;
  final void Function(String url) onLink;

  @override
  State<FoundWords> createState() => _FoundWordsState();
}

class _FoundWordsState extends State<FoundWords> {
  bool _whole = false;

  @override
  Widget build(BuildContext context) {
    final about = widget.text;
    final text = Directionality(
      textDirection: textDirectionOf(about),
      child: NetworkMessageText(
        body: about,
        style: Theme.of(context).textTheme.bodyMedium!.copyWith(height: 1.45),
        linkColor: Theme.of(context).colorScheme.primary,
        onOpenLink: (u) => widget.onLink('$u'),
      ),
    );
    if (_whole || (about.length < 500 && '\n'.allMatches(about).length < 9)) return text;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          height: 170,
          child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: text),
        ),
        TextButton(
          key: const ValueKey('found-page-whole'),
          onPressed: () => setState(() => _whole = true),
          child: Text(inlineText(context, 'Read all', 'خواندن همه')),
        ),
      ],
    );
  }
}

/// The card one thing of a found page stands in.
class FoundBox extends StatelessWidget {
  const FoundBox({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.only(bottom: 8)),
    child: Material(
      color: context.surfaceColor(SurfaceRole.card),
      clipBehavior: Clip.antiAlias,
      shape: context.style.shape(context.corner(20), side: context.surfaceEdge(SurfaceRole.card)),
      child: child,
    ),
  );
}
