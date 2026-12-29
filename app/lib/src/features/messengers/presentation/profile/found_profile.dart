import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' as intl;

import '../../../../core/l10n/inline_text.dart';
import '../../../../data/services/messenger_api.dart';
import '../../../../design/theme/style_context.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/app_tag.dart';
import '../../../../design/widgets/segmented_tab_bar.dart';
import '../../../../domain/models/found_at.dart';
import '../../../../domain/models/messenger_find.dart';
import '../../../../domain/models/messenger_group.dart';
import '../../../../shared/profile/profile_commands.dart';
import '../../../../shared/profile/profile_members.dart';
import '../../../../shared/profile/profile_page.dart';
import '../../../../shared/profile/profile_view.dart';
import '../found/found_actions.dart';
import '../found/found_bar.dart';
import '../found/found_list.dart';
import '../found/found_sheets.dart';
import '../network_mark.dart';
import '../row_avatar.dart';
import '../stories/story_rings.dart';
import '../stories/story_viewer.dart';
import 'found_profile_model.dart';
import 'profile_words.dart';

/// Someone found on a network, in the profile everyone in Buddy has: their numbers, what they tell for a day, what they say
/// of themselves, and what they posted. A network fills what it knows.
class FoundProfilePage extends StatelessWidget {
  const FoundProfilePage({super.key, required this.found, required this.actions});
  final FoundAt found;
  final FoundActions actions;

  MessengerApi get _api => actions.search.repo.api;
  String get _net => networkName(found.source.platform);

  @override
  Widget build(BuildContext context) {
    final reads = ProviderScope.containerOf(context, listen: false);
    return ProfilePage<FoundProfileModel>(create: () => FoundProfileModel(reads, actions, found), view: _view);
  }

  ProfileView _view(BuildContext context, FoundProfileModel model) {
    final f = model.about, a = f.hit, p = model.page, state = model.state;
    final url = a.url.isNotEmpty ? a.url : found.hit.url;
    final name = a.title.isEmpty ? a.handle : a.title;
    final facts = _facts(context, p), about = _about(context, model), note = _note(context, model), kept = model.kept;
    return ProfileView(
      banner: p == null || p.banner.isEmpty ? null : FoundPicture(url: _api.mediaUrl(p.banner) ?? '', cacheWidth: 1200),
      avatar: _avatar(context, model),
      name: name,
      status: [
        if (a.handle.isNotEmpty) isolated(atName(a.handle)),
        if (a.private) inlineText(context, 'Private account', 'حساب خصوصی'),
      ].join(' · '),
      verified: a.verified,
      warning: a.suspicious ? warningText(context, a.warning) : '',
      actions: [
        if (a.can.contains(FoundActs.follow)) _follow(context, model),
        if (p != null && p.message.isNotEmpty)
          ProfileCommands.message(context, model.busy ? null : () => _write(context, model)),
      ],
      menu: [
        if (a.handle.isNotEmpty) ProfileCommands.copyName(context, a.handle.replaceFirst('@', '')),
        if (url.isNotEmpty) ProfileCommands.share(context, url),
        if (url.isNotEmpty)
          ProfileCommand(
            id: 'profile-leave-buddy',
            icon: AppIcons.externalLink,
            label: inlineText(context, 'Open on $_net', 'باز کردن در $_net'),
            onTap: (context) => unawaited(actions.leave(context, url)),
          ),
      ],
      modules: [
        if (facts.isNotEmpty) ProfileModule(ProfilePlace.facts, ProfileFacts(facts)),
        if (kept.isNotEmpty)
          ProfileModule(
            ProfilePlace.stories,
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 16)),
              child: StoryRings(
                key: const ValueKey('profile-stories'),
                rings: kept,
                api: _api,
                fresh: const {},
                badges: false,
                onOpen: (i) => unawaited(openStories(context, kept, i, actions)),
              ),
            ),
          ),
        if (about.isNotEmpty)
          ProfileModule(
            ProfilePlace.about,
            ProfileSection(title: inlineText(context, 'About', 'درباره'), children: about),
          ),
        if (note.isNotEmpty)
          ProfileModule(ProfilePlace.note, ProfileNote(note, key: const ValueKey('profile-found-note'))),
      ],
      feed: ProfileFeed(
        above: Padding(
          padding: context.insets(const EdgeInsets.symmetric(vertical: 14)),
          child: p == null || p.tabs.length < 2
              ? null
              : SegmentedTabBar(
                  key: const ValueKey('found-page-tabs'),
                  labels: [for (final t in p.tabs) foundTabLabel(context, t)],
                  selectedIndex: p.tabs.indexOf(state.tab).clamp(0, p.tabs.length - 1),
                  onTap: (i) => model.show(p.tabs[i]),
                ),
        ),
        sliver: FoundItems(
          found: found,
          state: state,
          actions: actions,
          bar: (post) => FoundPostBar(
            found: FoundAt(found.source, post),
            actions: actions,
            onReplied: (mine) => model.replied(post, mine),
          ),
        ),
        // Where the network shows no posts, the note has said so.
        below: note.isEmpty || state.error.isNotEmpty ? FoundFoot(state, onRetry: model.retry) : null,
        onNearEnd: model.more,
      ),
    );
  }

  /// With a ring where they told something today, which a tap opens.
  Widget _avatar(BuildContext context, FoundProfileModel model) {
    final a = model.about.hit, today = model.today;
    final picture = RowAvatar(
      name: a.title.isEmpty ? a.handle : a.title,
      url: a.avatar.isEmpty ? null : _api.mediaUrl(a.avatar),
      network: found.source.platform,
      size: profileAvatarSize,
    );
    if (today == null) return picture;
    return Semantics(
      button: true,
      label: inlineText(context, 'Stories of ${a.title}', 'استوری ${a.title}'),
      child: GestureDetector(
        key: const ValueKey('profile-today'),
        onTap: () => unawaited(openStories(context, [today], 0, actions)),
        child: StoryRing(size: profileAvatarSize, fresh: model.isNew(today), child: picture),
      ),
    );
  }

  ProfileCommand _follow(BuildContext context, FoundProfileModel model) {
    final f = model.about, on = model.deeds.did(f, FoundActs.follow);
    return ProfileCommand(
      id: 'profile-follow',
      icon: on ? AppIcons.check : AppIcons.userRoundPlus,
      label: model.deeds.requested(f)
          ? inlineText(context, 'Requested', 'درخواست شد')
          : on
          ? inlineText(context, 'Following', 'دنبال می‌کنید')
          : inlineText(context, 'Follow', 'دنبال کردن'),
      onTap: (context) => unawaited(actions.act(context, f, FoundActs.follow)),
    );
  }

  /// Opens a chat with them; where a network opens one only with a first message, that is asked for.
  Future<void> _write(BuildContext context, FoundProfileModel model) => model.page?.message == 'first'
      ? _writeFirst(context, model, '')
      : model.run(() => actions.write(context, model.about));

  Future<void> _writeFirst(BuildContext context, FoundProfileModel model, String words) async {
    final f = model.about;
    final said = await askText(
      context,
      title: inlineText(context, 'Write to ${f.hit.title}', 'پیام به ${f.hit.title}'),
      text: inlineText(
        context,
        '$_net opens a chat with its first message.',
        '$_net گفتگو را با نخستین پیام باز می‌کند.',
      ),
      hint: inlineText(context, 'Write a first message', 'نخستین پیام را بنویسید'),
      action: inlineText(context, 'Send', 'فرستادن'),
      initial: words,
      lines: 4,
    );
    if (said == null || !context.mounted) return;
    final sent = await model.run(() => actions.firstMessage(context, f, said)) ?? true;
    // What was refused is there to be sent again.
    if (!sent && context.mounted) await _writeFirst(context, model, said);
  }

  static const _counts = ['posts', 'followers', 'following', 'likes'];

  List<ProfileFact> _facts(BuildContext context, FoundPage? p) => [
    for (final key in _counts)
      for (final (name, n) in p?.facts ?? const <(String, int)>[])
        if (name == key) (value: shortCount(context, n), label: foundFactLabel(context, key) ?? '', onTap: null),
  ];

  List<Widget> _about(BuildContext context, FoundProfileModel model) {
    final a = model.about.hit, p = model.page;
    final joined = [
      for (final (name, at) in p?.facts ?? const <(String, int)>[])
        if (name == 'joined') DateTime.fromMillisecondsSinceEpoch(at),
    ].firstOrNull;
    void link(String url) => unawaited(actions.link(context, url));
    return [
      if (a.text.isNotEmpty)
        Padding(
          key: const ValueKey('profile-about'),
          padding: context.insets(const EdgeInsets.fromLTRB(16, 14, 16, 14)),
          child: FoundWords(a.text, onLink: link),
        ),
      if (p != null && p.tags.isNotEmpty)
        Padding(
          padding: context.insets(const EdgeInsets.fromLTRB(16, 12, 16, 12)),
          child: Wrap(
            spacing: context.space(6),
            runSpacing: context.space(6),
            children: [for (final t in p.tags) AppTag(t)],
          ),
        ),
      for (final l in p?.links ?? const <ProfileLink>[])
        ProfileRow(
          label: l.label.isEmpty ? inlineText(context, 'Link', 'پیوند') : foundLinkLabel(context, l.label),
          value: l.url,
          icon: AppIcons.link,
          copy: false,
          maxLines: 2,
          onTap: () => link(l.url),
        ),
      if (joined != null)
        ProfileRow(
          label: inlineText(context, 'Joined', 'عضو شده'),
          value: intl.DateFormat.yMMMM(Localizations.localeOf(context).toString()).format(joined),
          icon: AppIcons.calendar,
          copy: false,
        ),
    ];
  }

  String _note(BuildContext context, FoundProfileModel model) => switch (model.page?.note) {
    'private' => inlineText(
      context,
      'This account is private. Only the people it lets in see its posts and stories.',
      'این حساب خصوصی است. فقط کسانی که می‌پذیرد پست‌ها و استوری‌هایش را می‌بینند.',
    ),
    'profile_closed' => inlineText(
      context,
      'LinkedIn lets no other app show profiles or posts, so only the name and picture are here.',
      'لینکدین اجازه نمی‌دهد برنامه‌ی دیگری نمایه یا پست‌ها را نشان دهد؛ برای همین فقط نام و عکس اینجاست.',
    ),
    _ => '',
  };
}
