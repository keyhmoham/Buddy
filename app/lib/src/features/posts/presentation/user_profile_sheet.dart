import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart' show NumberFormat;

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_shape.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/glass_surface.dart';
import '../../../design/widgets/page_parts.dart';
import '../../../design/widgets/panel_empty.dart';
import '../../../design/widgets/profile_parts.dart';
import '../../../design/widgets/row_parts.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../domain/models/bot.dart';
import '../../../domain/models/post.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar_editor.dart';
import '../domain/feed_post_mapper.dart';
import 'feed_post_card.dart';

/// The signed-in person's profile in the settings: who they are, what they
/// have, a field that publishes a post, and their posts.
class UserProfileSheet extends StatefulWidget {
  const UserProfileSheet({super.key, required this.dependencies});

  final AppDependencies dependencies;

  @override
  State<UserProfileSheet> createState() => _UserProfileSheetState();
}

class _UserProfileSheetState extends State<UserProfileSheet> {
  final composer = TextEditingController();
  List<SocialPost> _posts = const [];
  int _balance = 0;
  int _bots = 0;
  int _workspaces = 0;
  bool _loading = true;
  bool _publishing = false;
  String _displayName = '';
  String _bio = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    composer.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final service = widget.dependencies.service;
    try {
      final tree = await service.fetchMyMetadata();
      final profile = tree['profile'];
      if (profile is Map && mounted) {
        setState(() {
          _displayName = profile['displayName']?.toString().trim() ?? '';
          _bio = profile['bio']?.toString().trim() ?? '';
        });
      }
    } catch (_) {}
    try {
      final me = widget.dependencies.sessionController.session?.accountId ?? '';
      final results = await Future.wait([
        service.fetchUserPosts(me),
        service.fetchWallet(),
        service.fetchBots(),
        service.fetchSpaces(),
      ]);
      if (!mounted) return;
      setState(() {
        _posts = (results[0] as List).cast<SocialPost>();
        _balance = (results[1] as Wallet).available;
        _bots = (results[2] as List).length;
        _workspaces = (results[3] as List).length;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _loading = false);
    }
  }

  Future<void> _share() async {
    final session = widget.dependencies.sessionController.session;
    final id = session?.accountId ?? '';
    if (id.isEmpty) return;
    await Clipboard.setData(ClipboardData(text: id));
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(context.l10n.accountIdCopied)));
  }

  Future<void> _edit() async {
    final deps = widget.dependencies;
    String displayName = '';
    String bio = '';
    try {
      final tree = await deps.service.fetchMyMetadata();
      final profile = tree['profile'];
      if (profile is Map) {
        displayName = profile['displayName']?.toString() ?? '';
        bio = profile['bio']?.toString() ?? '';
      }
    } catch (_) {}
    if (!mounted) return;
    final result = await showAppForm<_EditProfileResult>(
      context,
      _EditProfileDialog(displayName: displayName, bio: bio),
    );
    if (result == null || !mounted) return;
    try {
      await deps.service.updateMetadata([
        {
          'op': 'set',
          'path': 'profile/displayName',
          'value': result.displayName,
        },
        {'op': 'set', 'path': 'profile/bio', 'value': result.bio},
      ]);
      if (!mounted) return;
      setState(() {
        _displayName = result.displayName;
        _bio = result.bio;
      });
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.profileUpdated)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.updateFailed(e))));
    }
  }

  Future<void> _publish() async {
    final body = composer.text.trim();
    if (body.isEmpty || _publishing) return;
    setState(() => _publishing = true);
    try {
      await widget.dependencies.service.createPost(body);
      composer.clear();
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.publishFailed(e))));
    }
    if (!mounted) return;
    setState(() => _publishing = false);
  }

  @override
  Widget build(BuildContext context) {
    final session = widget.dependencies.sessionController.session;
    final handle = session?.handle ?? 'guest';
    final name = _displayName.isEmpty ? handle : _displayName;
    String n(int v) =>
        NumberFormat.decimalPattern(Localizations.localeOf(context).languageCode).format(v);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileHero(
          avatar: AvatarEditor(
            service: widget.dependencies.service,
            avatar: widget.dependencies.sessionController.avatar,
            initials: name.characters.first.toUpperCase(),
            radius: profileAvatarSize / 2,
            subject: context.l10n.profilePicture,
            enabled: session?.isLoggedIn ?? false,
            identity: session?.accountId ?? '',
            onChanged: (id) async {
              await widget.dependencies.sessionController.setAvatar(id);
              if (mounted) setState(() {});
            },
          ),
          name: name,
          status: '\u200E@$handle',
        ),
        if (_bio.isNotEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.fromLTRB(16, 8, 16, 0)),
            child: Text(
              _bio,
              textAlign: TextAlign.center,
              textDirection: scriptDirectionOf(_bio),
            ),
          ),
        ProfileActions(
          children: [
            ProfileAction(
              icon: AppIcons.pencil,
              label: context.l10n.edit,
              onTap: _edit,
            ),
            ProfileAction(
              icon: AppIcons.share,
              label: context.l10n.share,
              onTap: _share,
            ),
          ],
        ),
        SizedBox(height: context.space(12)),
        ListCard(
          children: [
            Padding(
              padding: context.insets(const EdgeInsets.symmetric(vertical: 12)),
              child: Row(
                children: [
                  for (final (value, label) in [
                    (_posts.length, context.l10n.posts),
                    (_bots, context.l10n.bots),
                    (_balance, context.l10n.credits),
                    (_workspaces, context.l10n.spaces),
                  ])
                    Expanded(
                      child: Column(
                        children: [
                          Text(
                            n(value),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          Text(label, style: AppRow.subtitleStyle(context)),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
        SizedBox(height: context.space(12)),
        GlassSurface(
          borderRadius: context.corners(AppShape.inner),
          child: Padding(
            padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(14, 8, 8, 8)),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(
                  child: Padding(
                    padding: context.insets(const EdgeInsets.symmetric(vertical: 8)),
                    child: TextField(
                      controller: composer,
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
                  busy: _publishing,
                  onPressed: _publish,
                ),
              ],
            ),
          ),
        ),
        SectionTitle(context.l10n.yourPosts),
        if (_loading)
          const SkeletonList(itemCount: 2, item: SkeletonPost())
        else if (_posts.isEmpty)
          Padding(
            padding: context.insets(const EdgeInsets.symmetric(vertical: 24)),
            child: PanelEmpty(
              compact: true,
              icon: AppIcons.notebookPen,
              title: context.l10n.noPostsYet,
              message: context.l10n.publishYourFirstSignalAbove,
            ),
          )
        else
          for (final p in _posts)
            FeedPostCard(
              key: ValueKey('my-post-${p.id}'),
              post: feedPostFromServer(p),
              dependencies: widget.dependencies,
              onToggleLike: () => _toggleLike(p),
              onEdited: (body) => _replace(
                p.id,
                (old) => old.copyWith(body: body, editedAt: DateTime.now()),
              ),
              onDeleted: () => setState(
                () => _posts = _posts.where((old) => old.id != p.id).toList(),
              ),
              onShared: _load,
            ),
      ],
    );
  }

  void _replace(String id, SocialPost Function(SocialPost) change) => setState(
    () => _posts = [for (final p in _posts) p.id == id ? change(p) : p],
  );

  Future<void> _toggleLike(SocialPost post) async {
    final liked = !post.likedByMe;
    _replace(
      post.id,
      (p) => p.withLike(
        likes: liked ? p.likes + 1 : (p.likes > 0 ? p.likes - 1 : 0),
        likedByMe: liked,
      ),
    );
    try {
      if (liked) {
        await widget.dependencies.service.likePost(post.id);
      } else {
        await widget.dependencies.service.unlikePost(post.id);
      }
    } catch (_) {
      if (mounted) _replace(post.id, (_) => post);
    }
  }
}

class _EditProfileResult {
  const _EditProfileResult(this.displayName, this.bio);
  final String displayName;
  final String bio;
}

class _EditProfileDialog extends StatefulWidget {
  const _EditProfileDialog({required this.displayName, required this.bio});
  final String displayName;
  final String bio;
  @override
  State<_EditProfileDialog> createState() => _EditProfileDialogState();
}

class _EditProfileDialogState extends State<_EditProfileDialog> {
  late final nameController = TextEditingController(text: widget.displayName);
  late final bioController = TextEditingController(text: widget.bio);

  @override
  void dispose() {
    nameController.dispose();
    bioController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    icon: AppIcons.pencil,
    title: context.l10n.editProfile,
    submit: context.l10n.save,
    onSubmit: () => Navigator.pop(
      context,
      _EditProfileResult(nameController.text.trim(), bioController.text.trim()),
    ),
    children: [
      TextField(
        controller: nameController,
        autofocus: true,
        decoration: InputDecoration(labelText: context.l10n.displayName),
      ),
      TextField(
        controller: bioController,
        maxLines: 3,
        decoration: InputDecoration(labelText: context.l10n.bio),
      ),
    ],
  );
}
