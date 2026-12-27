import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../design/theme/halo_ring_cache.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/profile_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../shared/profile/profile_commands.dart';
import '../../../shared/profile/profile_page.dart';
import '../../../shared/profile/profile_view.dart';
import '../../../shared/widgets/avatar_editor.dart';
import 'author_posts.dart';
import 'my_profile_model.dart';
import '../../../data/providers.dart';

/// The signed-in person's own profile, inside the settings: the same as
/// everyone's, with what only they can do.
class MyProfile extends ConsumerStatefulWidget {
  const MyProfile({super.key});

  @override
  ConsumerState<MyProfile> createState() => _MyProfileState();
}

class _MyProfileState extends ConsumerState<MyProfile> {
  late final _model = MyProfileModel(
    service: ref.read(buddyServiceProvider),
    session: ref.read(sessionProvider.notifier),
    accountId: ref.read(accountIdProvider),
    handle: ref.read(sessionProvider).session?.handle ?? 'guest',
  );
  final _draft = TextEditingController();

  @override
  void initState() {
    super.initState();
    unawaited(_model.load());
  }

  @override
  void dispose() {
    _model.dispose();
    _draft.dispose();
    super.dispose();
  }

  Future<void> _edit() async {
    final edit = await showAppForm<_Edit>(
      context,
      _EditForm((name: _model.displayName, bio: _model.bio)),
    );
    if (edit == null || !mounted) return;
    final l10n = context.l10n;
    await context.change(_model, () async {
      await _model.edit(displayName: edit.name, bio: edit.bio);
      return l10n.profileUpdated;
    }, failed: l10n.updateFailed);
  }

  Future<void> _copyId() async {
    await Clipboard.setData(ClipboardData(text: _model.accountId));
    if (mounted) context.showMessage(context.l10n.accountIdCopied);
  }

  Future<void> _publish() async {
    final body = _draft.text.trim();
    if (body.isEmpty) return;
    await context.change(_model, () async {
      await _model.publish(body);
      _draft.clear();
    }, failed: context.l10n.publishFailed);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: _model,
    builder: (context, _) =>
        _model.ready ? ProfileContent(_view(context)) : const ProfileSkeleton(),
  );

  ProfileView _view(BuildContext context) {
    final m = _model, l10n = context.l10n;
    final numbers = NumberFormat.decimalPattern(
      Localizations.localeOf(context).languageCode,
    );
    ProfileFact fact(int? n, String label) =>
        (value: n == null ? '–' : numbers.format(n), label: label, onTap: null);
    return ProfileView(
      avatar: AvatarEditor(
        service: m.service,
        avatar: ref.watch(sessionProvider).avatar,
        name: m.name,
        size: profileAvatarSize,
        subject: l10n.profilePicture,
        enabled: m.accountId.isNotEmpty,
        identity: HaloRingCache.person(m.accountId),
        onChanged: m.setAvatar,
      ),
      name: m.name,
      status: '\u200E@${m.handle}',
      actions: [
        ProfileCommands.edit(context, m.busy ? null : _edit),
        ProfileCommands.share(
          context,
          l10n.onBuddy(m.name, m.handle),
          about: m.bio,
        ),
        if (m.accountId.isNotEmpty)
          ProfileCommand(
            id: 'profile-copy-id',
            icon: AppIcons.copy,
            label: inlineText(context, 'Copy ID', 'کپی شناسه'),
            onTap: (_) => unawaited(_copyId()),
          ),
      ],
      modules: [
        ProfileModule(
          ProfilePlace.facts,
          ProfileFacts([
            fact(m.posts?.length, l10n.posts),
            fact(m.bots, l10n.bots),
            fact(m.credits, l10n.credits),
            fact(m.spaces, l10n.spaces),
          ]),
        ),
        if (m.bio.isNotEmpty)
          ProfileModule(
            ProfilePlace.about,
            ProfileSection(
              title: inlineText(context, 'About', 'درباره'),
              children: [
                ProfileRow(
                  key: const ValueKey('profile-about'),
                  label: l10n.bio,
                  value: m.bio,
                ),
              ],
            ),
          ),
        ProfileModule(
          ProfilePlace.posts,
          AuthorPostList(
            model: m,
            title: l10n.yourPosts,
            none: l10n.noPostsYet,
            hint: l10n.publishYourFirstSignalAbove,
            above: _Composer(
              controller: _draft,
              busy: m.busy,
              onPublish: _publish,
            ),
          ),
        ),
      ],
    );
  }
}

/// Where the person writes a post.
class _Composer extends StatelessWidget {
  const _Composer({
    required this.controller,
    required this.busy,
    required this.onPublish,
  });
  final TextEditingController controller;
  final bool busy;
  final VoidCallback onPublish;

  @override
  Widget build(BuildContext context) => GlassSurface(
    borderRadius: context.corners(AppShape.inner),
    child: Padding(
      padding: context.insetsDirectional(
        const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 8),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: Padding(
              padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
              child: TextField(
                controller: controller,
                minLines: 1,
                maxLines: 4,
                decoration: InputDecoration.collapsed(
                  hintText: context.l10n.shareAThesisChartOrSignal,
                ),
              ),
            ),
          ),
          SizedBox(width: context.space(8)),
          RowButton(
            label: context.l10n.publish,
            busy: busy,
            onPressed: onPublish,
          ),
        ],
      ),
    ),
  );
}

typedef _Edit = ({String name, String bio});

class _EditForm extends StatefulWidget {
  const _EditForm(this.now);
  final _Edit now;

  @override
  State<_EditForm> createState() => _EditFormState();
}

class _EditFormState extends State<_EditForm> {
  late final _name = TextEditingController(text: widget.now.name);
  late final _bio = TextEditingController(text: widget.now.bio);

  @override
  void dispose() {
    _name.dispose();
    _bio.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    icon: AppIcons.pencil,
    title: context.l10n.editProfile,
    submit: context.l10n.save,
    onSubmit: () => Navigator.pop<_Edit>(context, (
      name: _name.text.trim(),
      bio: _bio.text.trim(),
    )),
    children: [
      TextField(
        controller: _name,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.displayName),
      ),
      TextField(
        controller: _bio,
        maxLines: 3,
        decoration: InputDecoration(labelText: context.l10n.bio),
      ),
    ],
  );
}
