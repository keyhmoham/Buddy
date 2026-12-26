part of 'workspace_screen.dart';

/// Opens the profile of the account [accountId] (known as [handle]): who
/// they are, their posts, and following them.
void showAccountProfile(
  BuildContext context,
  AppDependencies dependencies, {
  required String accountId,
  String handle = '',
}) => _openEntityProfile(context, 'Users', handle, dependencies, '', accountId);

/// [section] says what kind of thing it is, always by the same word: Users, Agents, Apps, Spaces or Rooms. It is never shown,
/// so it is not translated.
void _openEntityProfile(
  BuildContext context,
  String section,
  String title, [
  AppDependencies? dependencies,
  String spaceId = '',
  String entityId = '',
]) {
  final profile = _EntityProfileScreen(
    section: section == 'Spaces' ? 'Workspaces' : section,
    title: title,
    dependencies: dependencies,
    spaceId: spaceId,
    entityId: entityId,
  );
  showFloatingPanel(
    context,
    profile,
    maxWidth: 700,
    maxHeight: 760,
    barrierLabel: context.l10n.closeProfile,
  );
}

class _EntityProfileScreen extends StatefulWidget {
  const _EntityProfileScreen({
    required this.section,
    required this.title,
    this.dependencies,
    this.spaceId = '',
    this.entityId = '',
  });
  final String section, title;
  final AppDependencies? dependencies;

  /// The entity's id when a search result knows it (a bot, an account or a
  /// space): the profile loads it directly instead of matching [title].
  final String entityId;

  /// The workspace the profile was opened from (used to install agents/tools).
  final String spaceId;
  @override
  State<_EntityProfileScreen> createState() => _EntityProfileScreenState();
}

class _EntityProfileScreenState extends State<_EntityProfileScreen> {
  bool _loading = true;
  bool _busy = false;
  String? _error;

  // Resolved entity profiles (real backend data).
  BotProfile? _bot;
  UserProfile? _user;
  SpaceProfile? _space;
  RoomProfile? _room;
  List<SocialPost> _posts = const [];
  bool _inSpace =
      false; // agent/tool already installed in the current workspace

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final deps = widget.dependencies;
    if (deps == null) {
      setState(() => _loading = false);
      return;
    }
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final service = deps.service;
      switch (widget.section) {
        case 'Agents':
        case 'Apps':
          if (widget.entityId.isNotEmpty) {
            final prof = await service.fetchBotProfile(widget.entityId);
            if (mounted) {
              setState(() {
                _bot = prof;
                _loading = false;
              });
            }
            return;
          }
          var bots = await service.fetchBots();
          var bot = bots
              .where(
                (b) => widget.section == 'Agents'
                    ? b.isAgent
                    : (b.isTool && !b.isSandbox),
              )
              .where((b) => b.name == widget.title)
              .firstOrNull;
          // Agents/tools opened from a workspace tab are space bots; resolve
          // them from the workspace too when the global list has no match.
          if (bot == null && widget.spaceId.isNotEmpty) {
            try {
              final sb = await service.fetchSpaceBots(widget.spaceId);
              bot = sb
                  .where(
                    (b) => widget.section == 'Agents'
                        ? b.isAgent
                        : (b.isTool && !b.isSandbox),
                  )
                  .where((b) => b.name == widget.title)
                  .firstOrNull;
            } catch (_) {}
          }
          if (bot != null) {
            final resolved = bot;
            final prof = await service.fetchBotProfile(resolved.id);
            var inSpace = false;
            if (widget.spaceId.isNotEmpty) {
              try {
                final sb = await service.fetchSpaceBots(widget.spaceId);
                inSpace = sb.any(
                  (b) =>
                      b.id == resolved.id || b.accountId == resolved.accountId,
                );
              } catch (_) {}
            }
            if (mounted) {
              setState(() {
                _bot = prof;
                _inSpace = inSpace;
                _loading = false;
              });
            }
          } else if (mounted) {
            setState(() {
              _error = context.l10n.notFound;
              _loading = false;
            });
          }
          return;
        case 'Users':
          final String? accountId;
          if (widget.entityId.isNotEmpty) {
            accountId = widget.entityId;
          } else {
            final users = await service.searchUsers(widget.title, limit: 10);
            accountId = users
                .where(
                  (u) =>
                      u.handle == widget.title ||
                      u.handle.contains(widget.title),
                )
                .firstOrNull
                ?.id;
          }
          if (accountId != null) {
            final prof = await service.fetchUserProfile(accountId);
            final posts = await service.fetchUserPosts(accountId);
            if (mounted) {
              setState(() {
                _user = prof;
                _posts = posts;
                _loading = false;
              });
            }
          } else if (mounted) {
            setState(() {
              _error = context.l10n.notFound;
              _loading = false;
            });
          }
          return;
        case 'Workspaces':
          final String? spaceId;
          if (widget.entityId.isNotEmpty) {
            spaceId = widget.entityId;
          } else {
            final spaces = await service.fetchSpaces();
            spaceId = spaces
                .where(
                  (s) =>
                      s.name == widget.title || s.name.contains(widget.title),
                )
                .firstOrNull
                ?.id;
          }
          if (spaceId != null) {
            final prof = await service.fetchSpaceProfile(spaceId);
            if (mounted) {
              setState(() {
                _space = prof;
                _loading = false;
              });
            }
          } else if (mounted) {
            setState(() {
              _error = context.l10n.notFound;
              _loading = false;
            });
          }
          return;
        case 'Rooms':
          if (widget.entityId.isNotEmpty) {
            final prof = await service.fetchRoomProfile(widget.entityId);
            if (mounted) {
              setState(() {
                _room = prof;
                _loading = false;
              });
            }
            return;
          }
          // Look in the workspace the room was opened from before the rest.
          final spaceIds = [
            if (widget.spaceId.isNotEmpty) widget.spaceId,
            for (final sp in await service.fetchSpaces())
              if (sp.id != widget.spaceId) sp.id,
          ];
          for (final spaceId in spaceIds) {
            final rooms = await service.fetchRoomsForSpace(spaceId);
            final room = rooms
                .where(
                  (r) =>
                      r.name == widget.title || r.name.contains(widget.title),
                )
                .firstOrNull;
            if (room != null) {
              final prof = await service.fetchRoomProfile(room.id);
              if (mounted) {
                setState(() {
                  _room = prof;
                  _loading = false;
                });
              }
              return;
            }
          }
          if (mounted) {
            setState(() {
              _error = context.l10n.notFound;
              _loading = false;
            });
          }
          return;
        default:
          if (mounted) setState(() => _loading = false);
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString();
          _loading = false;
        });
      }
    }
  }

  void _snack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  /// Whoever this profile is, a direct chat with them is one tap away: a person or an agent, never oneself.
  bool get _canMessage {
    final deps = widget.dependencies;
    if (deps == null) return false;
    final me = deps.sessionController.session?.accountId ?? '';
    final u = _user;
    if (u != null) return u.id.isNotEmpty && u.id != me;
    return _bot != null && _bot!.id.isNotEmpty;
  }

  /// Opens (or starts) the direct chat with this profile and shows it over whatever the profile was opened from.
  Future<void> _message() async {
    final deps = widget.dependencies;
    final peer = _user?.id ?? _bot?.id ?? '';
    if (deps == null || peer.isEmpty || _busy) return;
    setState(() => _busy = true);
    // The profile closes; the root navigator outlives it, so the chat can still open over the page below.
    final host = Navigator.of(context, rootNavigator: true).context;
    try {
      final chat = await deps.service.openDirect(peer);
      if (!mounted) return;
      Navigator.pop(context);
      await AppRoutes.current.openChat(host, deps, chat);
    } catch (e) {
      if (mounted) _snack(context.l10n.couldNotStartChat(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _performAction() async {
    final deps = widget.dependencies;
    if (deps == null || _busy) return;
    setState(() => _busy = true);
    try {
      if (widget.section == 'Users') {
        final u = _user;
        if (u == null) return;
        if (u.amFollowing) {
          await deps.service.unfollowUser(u.id);
          _snack(context.l10n.unfollowed(u.handle));
        } else {
          await deps.service.followUser(u.id);
          _snack(context.l10n.following(u.handle));
        }
        final updated = await deps.service.fetchUserProfile(u.id);
        if (mounted) setState(() => _user = updated);
        return;
      }
      if (widget.section == 'Agents' || widget.section == 'Apps') {
        final b = _bot;
        if (b == null) return;
        if (_inSpace) {
          _snack(context.l10n.isAlreadyInThisWorkspace(b.name));
          return;
        }
        if (widget.spaceId.isNotEmpty) {
          await deps.service.addBotToSpace(widget.spaceId, b.id);
          if (mounted) setState(() => _inSpace = true);
          _snack(context.l10n.addedToThisWorkspace(b.name));
          if (b.kind == 'tool' && mounted) {
            await connectMcpToolIfNeeded(
              context,
              deps.service,
              botId: b.id,
              spaceId: widget.spaceId,
              name: b.name,
            );
          }
        } else if (b.listing.isNotEmpty) {
          await deps.service.installListing(
            b.listing['listing_id'] as String? ?? '',
          );
          if (mounted) setState(() => _inSpace = true);
          _snack(context.l10n.installed2(b.name));
        } else {
          _snack(context.l10n.openAWorkspaceToInstall(b.name));
        }
        return;
      }
      if (widget.section == 'Workspaces') {
        final s = _space;
        if (s == null) return;
        if (s.amMember) {
          _snack(context.l10n.youAreAlreadyAMemberOf(s.name));
          return;
        }
        await deps.service.joinSpace(s.id);
        if (mounted) {
          setState(
            () => _space = SpaceProfile(
              id: s.id,
              name: s.name,
              description: s.description,
              public: s.public,
              home: s.home,
              ownerId: s.ownerId,
              ownerHandle: s.ownerHandle,
              memberCount: s.memberCount + 1,
              agentCount: s.agentCount,
              roomCount: s.roomCount,
              rooms: s.rooms,
              postCount: s.postCount,
              fileCount: s.fileCount,
              amMember: true,
              metadata: s.metadata,
              avatar: s.avatar,
            ),
          );
        }
        _snack(context.l10n.joined2(s.name));
        return;
      }
      if (widget.section == 'Rooms') {
        final r = _room;
        if (r == null) return;
        if (r.amMember) {
          _snack(context.l10n.youAreAlreadyAMemberOf(r.name));
          return;
        }
        if (r.spaceId.isNotEmpty) {
          await deps.service.joinSpace(r.spaceId);
          if (mounted) {
            setState(
              () => _room = RoomProfile(
                id: r.id,
                name: r.name,
                topic: r.topic,
                spaceId: r.spaceId,
                spaceName: r.spaceName,
                memberCount: r.memberCount + 1,
                agentCount: r.agentCount,
                messageCount: r.messageCount,
                fileCount: r.fileCount,
                amMember: true,
                recentMessages: r.recentMessages,
              ),
            );
          }
          _snack(context.l10n.joined3(r.spaceName));
        }
        return;
      }
    } catch (e) {
      _snack(context.l10n.actionFailed(e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  String get singular => switch (widget.section) {
    'Users' => context.l10n.person,
    'Agents' => context.l10n.agent,
    'Apps' => context.l10n.app,
    'Workspaces' => context.l10n.workspace,
    'Rooms' => context.l10n.room2,
    _ => context.l10n.profile,
  };

  /// The picture of the person, agent, app or workspace shown.
  String get _avatar => _user?.avatar ?? _bot?.avatar ?? _space?.avatar ?? '';

  bool get _loaded =>
      _user != null || _bot != null || _space != null || _room != null;

  /// The loaded entity's name, or the title it was opened with until then.
  String get _name {
    final name = _user?.name ?? _bot?.name ?? _space?.name ?? _room?.name ?? '';
    return name.isEmpty ? widget.title : name;
  }

  /// The line under the name: who the entity is, from its loaded profile.
  String get _subtitle {
    final u = _user;
    if (u != null) {
      return [
        '@${u.handle}',
        if (u.kind != 'user') u.kind,
        if (u.status != 'active') u.status,
      ].join(' · ');
    }
    final b = _bot;
    if (b != null) {
      return [
        if (b.vmType.isNotEmpty) b.vmType.toUpperCase(),
        if (b.ownerHandle.isNotEmpty) context.l10n.by2(b.ownerHandle),
      ].join(' · ');
    }
    final s = _space;
    if (s != null) {
      return [
        s.public ? context.l10n.public : context.l10n.private,
        if (s.ownerHandle.isNotEmpty) context.l10n.by2(s.ownerHandle),
      ].join(' · ');
    }
    final r = _room;
    if (r != null && r.spaceName.isNotEmpty) return 'in ${r.spaceName}';
    return '';
  }

  /// The entity's own words about itself: a bio, description or topic.
  String get _about =>
      _user?.bio ??
      _bot?.description ??
      _space?.description ??
      _room?.topic ??
      '';

  IconData get icon => switch (widget.section) {
    'Users' => AppIcons.person,
    'Agents' => AppIcons.bot,
    'Apps' => AppIcons.puzzle,
    'Workspaces' => AppIcons.hub,
    'Rooms' => AppIcons.messagesSquare,
    _ => AppIcons.shapes,
  };

  /// The primary action's label and whether it is already done.
  (String, bool)? get _action {
    final u = _user;
    if (u != null)
      return u.amFollowing ? (inlineText(context, 'Following', 'دنبال می‌کنید'), true) : (inlineText(context, 'Follow', 'دنبال کردن'), false);
    final b = _bot;
    if (b != null)
      return _inSpace ? (inlineText(context, 'Added', 'افزوده شد'), true) : (inlineText(context, 'Add to workspace', 'افزودن به فضا'), false);
    final s = _space;
    if (s != null)
      return s.amMember ? (inlineText(context, 'Joined', 'عضو هستید'), true) : (inlineText(context, 'Join workspace', 'پیوستن به فضا'), false);
    final r = _room;
    if (r != null) return r.amMember ? (inlineText(context, 'Joined', 'عضو هستید'), true) : (inlineText(context, 'Join room', 'پیوستن به اتاق'), false);
    return null;
  }

  List<(String, String, VoidCallback?)> get stats {
    final u = _user;
    final deps = widget.dependencies;
    if (u != null) {
      return [
        (
          '${u.followers}',
          appL10n.data('Followers'),
          deps == null
              ? null
              : () => _showAccountList(context, deps, u.id, false),
        ),
        (
          '${u.following}',
          appL10n.data('Following'),
          deps == null
              ? null
              : () => _showAccountList(context, deps, u.id, true),
        ),
        ('${_posts.length}', 'Posts', null),
      ];
    }
    final b = _bot;
    if (b != null) {
      return [
        (b.status.isEmpty ? '—' : b.status, appL10n.data('Status'), null),
        ('${b.installs}', appL10n.data('Installs'), null),
        (_fmtDuration(b.uptimeSec), appL10n.data('Uptime'), null),
      ];
    }
    final s = _space;
    if (s != null) {
      return [
        ('${s.memberCount}', appL10n.data('Members'), null),
        ('${s.roomCount}', 'Rooms', null),
        ('${s.postCount}', 'Posts', null),
      ];
    }
    final r = _room;
    if (r != null) {
      return [
        ('${r.memberCount}', appL10n.data('Members'), null),
        ('${r.agentCount}', 'Agents', null),
        ('${r.messageCount}', 'Messages', null),
      ];
    }
    return const [];
  }

  /// Shares the entity through the platform's share sheet, copying the
  /// text instead where there is none.
  Future<void> _share(BuildContext buttonContext) async {
    final u = _user;
    final text = u != null
        ? context.l10n.onBuddy(_name, u.handle)
        : context.l10n.onBuddy2(singular, _name);
    final box = buttonContext.findRenderObject() as RenderBox?;
    final origin = box != null && box.hasSize
        ? box.localToGlobal(Offset.zero) & box.size
        : null;
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: _about.isEmpty ? text : '$text\n\n$_about',
          subject: text,
          sharePositionOrigin: origin,
        ),
      );
    } catch (_) {
      await Clipboard.setData(ClipboardData(text: text));
      _snack(context.l10n.sharingIsNotAvailableHereThe);
    }
  }

  @override
  Widget build(BuildContext context) {
    final action = _action;
    final stats = this.stats;
    final about = _about;
    final deps = widget.dependencies;
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppMetrics.gutter,
        8,
        AppMetrics.gutter,
        28,
      ),
      children: [
        Align(
          alignment: AlignmentDirectional.centerEnd,
          child: RoundAction(
            icon: AppIcons.close,
            tooltip: context.l10n.close,
            onPressed: () => Navigator.pop(context),
          ),
        ),
        ProfileHero(
          avatar: _heroAvatar(),
          name: _name,
          status: _loading ? context.l10n.loading : _subtitle,
          bot: _bot != null,
        ),
        ProfileActions(
          children: [
            if (_canMessage)
              ProfileAction(
                key: const ValueKey('profile-message'),
                icon: AppIcons.chat,
                label: inlineText(context, 'Message', 'پیام'),
                onTap: _busy ? null : _message,
              ),
            if (action != null)
              ProfileAction(
                key: const ValueKey('profile-action'),
                icon: action.$2 ? AppIcons.check : AppIcons.plus,
                label: action.$1,
                onTap: _busy ? null : _performAction,
              ),
            if (_loaded)
              Builder(
                builder: (buttonContext) => ProfileAction(
                  icon: AppIcons.share,
                  label: context.l10n.share,
                  onTap: () => _share(buttonContext),
                ),
              ),
          ],
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(top: 16),
            child: Text(
              _error!,
              textAlign: TextAlign.center,
              style: AppRow.subtitleStyle(
                context,
              ).copyWith(color: context.palette.danger),
            ),
          ),
        if (_loading)
          const Padding(
            padding: EdgeInsets.only(top: 16),
            child: SkeletonBox(height: 72, radius: AppShape.inner),
          )
        else ...[
          if (stats.isNotEmpty) ...[
            const SizedBox(height: 12),
            ListCard(children: [_FactsRow(stats)]),
          ],
          ProfileSection(
            title: inlineText(context, 'About', 'درباره'),
            children: [
              if (about.isNotEmpty)
                ProfileRow(
                  label: inlineText(context, 'In their own words', 'معرفی'),
                  value: about,
                ),
            ],
          ),
        ],
        if (_user case final u?)
          _PersonProfileDetail(user: u, posts: _posts, dependencies: deps)
        else if (_bot case final b?)
          _BotProfileDetail(bot: b, dependencies: deps)
        else if (_space case final s?)
          _WorkspaceProfileDetail(space: s, dependencies: deps)
        else if (_room case final r?)
          _RoomProfileDetail(room: r, dependencies: deps),
      ],
    );
  }

  Widget _heroAvatar() {
    const size = profileAvatarSize;
    if (_bot case final b?) {
      return BotAvatar(
        bot: Bot(
          id: b.id,
          ownerId: b.ownerId,
          accountId: '',
          name: b.name,
          kind: b.kind.isNotEmpty
              ? b.kind
              : (widget.section == 'Apps' ? 'tool' : 'agent'),
          vmType: b.vmType,
          status: b.status,
          avatar: b.avatar,
        ),
        radius: size / 2,
      );
    }
    final corners = context.avatarBorderRadius(size);
    return AvatarFace(
      size: size,
      borderRadius: corners,
      backgroundColor: context.palette.avatar,
      child: AvatarPicture(
        avatar: _avatar,
        size: size,
        borderRadius: corners,
        fallback: widget.section == 'Users'
            ? LetterTile(_name, size: size)
            : Center(
                child: Icon(icon, size: 40, color: context.palette.onAvatar),
              ),
      ),
    );
  }

  static void _showAccountList(
    BuildContext context,
    AppDependencies deps,
    String userId,
    bool following,
  ) {
    final title = following ? context.l10n.following2 : context.l10n.followers;
    showFloatingPanel(
      context,
      FutureBuilder<List<AccountSummary>>(
        future: following
            ? deps.service.fetchFollowing(accountId: userId)
            : deps.service.fetchFollowers(accountId: userId),
        builder: (sheet, snap) {
          final list = snap.data ?? const <AccountSummary>[];
          final done = snap.connectionState == ConnectionState.done;
          return ListView(
            padding: const EdgeInsets.all(AppMetrics.gutter),
            children: [
              Row(
                children: [
                  Expanded(
                    child: SheetTitle(
                      done
                          ? '$title · ${localDigits(context, '${list.length}')}'
                          : title,
                    ),
                  ),
                  RoundAction(
                    icon: AppIcons.close,
                    tooltip: context.l10n.close,
                    onPressed: () => Navigator.pop(sheet),
                  ),
                ],
              ),
              if (!done)
                const SkeletonList(itemCount: 4)
              else if (list.isEmpty)
                PanelEmpty(icon: AppIcons.usersRound, title: context.l10n.noneYet, message: '', compact: true)
              else
                ListCard(
                  children: [
                    for (final account in list)
                      AppRow(
                        leading: Builder(
                          builder: (context) {
                            final picture = Avatars.of(account.avatar);
                            return AvatarFace(
                              size: AppMetrics.avatar,
                              borderRadius: context.avatarBorderRadius(
                                AppMetrics.avatar,
                              ),
                              backgroundColor: Colors.transparent,
                              foregroundImage: picture,
                              onImageError: picture == null
                                  ? null
                                  : (_, _) {},
                              child: LetterTile(account.handle),
                            );
                          },
                        ),
                        title: '@${account.handle}',
                        titleDirection: TextDirection.ltr,
                        end: const RowArrow(),
                        onTap: () {
                          Navigator.pop(sheet);
                          showAccountProfile(
                            context,
                            deps,
                            accountId: account.id,
                            handle: account.handle,
                          );
                        },
                      ),
                  ],
                ),
            ],
          );
        },
      ),
      maxWidth: 480,
      maxHeight: 560,
      barrierLabel: context.l10n.closeProfile,
    );
  }
}

/// A few numbers side by side, each over what it counts.
class _FactsRow extends StatelessWidget {
  const _FactsRow(this.facts);
  final List<(String, String, VoidCallback?)> facts;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      for (final (value, label, onTap) in facts)
        Expanded(
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Column(
                children: [
                  Text(
                    localDigits(context, appL10n.data(value)),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  Text(
                    appL10n.data(label),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: AppRow.subtitleStyle(context),
                  ),
                ],
              ),
            ),
          ),
        ),
    ],
  );
}

class _EmptyNote extends StatelessWidget {
  const _EmptyNote(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => SizedBox(
    height: AppMetrics.row,
    child: Center(child: Text(text, style: AppRow.subtitleStyle(context))),
  );
}

class _PersonProfileDetail extends StatelessWidget {
  const _PersonProfileDetail({
    required this.user,
    required this.posts,
    this.dependencies,
  });
  final UserProfile user;
  final List<SocialPost> posts;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => ProfileSection(
    title: context.l10n.recentPosts,
    children: [
      if (posts.isEmpty) _EmptyNote(context.l10n.noPostsYet2),
      for (final p in posts.take(5))
        Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              RichPostContent(
                p.body,
                headers: dependencies?.service.authHeaders() ?? const {},
                resolveUrl: dependencies?.service.resolveContentUrl,
              ),
              const SizedBox(height: 4),
              Text(
                agoOf(context, p.createdAt),
                style: AppRow.subtitleStyle(context),
              ),
            ],
          ),
        ),
    ],
  );
}

/// The detail of an agent or an app (tool): both are bots on a VM.
class _BotProfileDetail extends StatelessWidget {
  const _BotProfileDetail({required this.bot, this.dependencies});
  final BotProfile bot;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) {
    final deps = dependencies;
    final cpu = bot.resources['cpu'] as num?;
    final ram = bot.resources['memory_mb'] as num?;
    final disk = bot.resources['disk_mb'] as num?;
    final costPerMinute = bot.cost['per_minute'] as num?;
    final category = bot.listing['category'] as String? ?? '';
    Widget row(IconData icon, String label, String value) => ProfileRow(
      icon: icon,
      label: label,
      value: localDigits(context, value),
      copy: false,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ProfileSection(
          title: context.l10n.runtime,
          children: [
            if (bot.vmType.isNotEmpty)
              row(AppIcons.activity, 'VM', bot.vmType.toUpperCase()),
            row(
              AppIcons.layoutGrid,
              context.l10n.frontend,
              bot.hasFrontend ? 'Elpian' : appL10n.data('None'),
            ),
            if (bot.imageRef.isNotEmpty)
              ProfileRow(
                icon: AppIcons.layers,
                label: context.l10n.image,
                value: bot.imageRef,
              ),
            if (cpu != null) row(AppIcons.brain, 'CPU', '$cpu vCPU'),
            if (ram != null) row(AppIcons.brain, 'RAM', '$ram MB'),
            if (disk != null)
              row(AppIcons.brain, context.l10n.disk, '$disk MB'),
          ],
        ),
        ProfileSection(
          title: context.l10n.usage,
          children: [
            row(AppIcons.chartColumn, context.l10n.tokens, '${bot.tokens}'),
            if (costPerMinute != null)
              row(
                AppIcons.wallet,
                inlineText(context, 'Cost per minute', 'هزینه‌ی هر دقیقه'),
                '$costPerMinute',
              ),
          ],
        ),
        if (bot.listing.isNotEmpty)
          ProfileSection(
            title: context.l10n.marketplace,
            children: [
              row(
                AppIcons.store,
                context.l10n.price,
                bot.price == 0 ? appL10n.data('Free') : '${bot.price}',
              ),
              if (category.isNotEmpty)
                row(
                  AppIcons.shapes,
                  context.l10n.category,
                  appL10n.dataLoose(category),
                ),
            ],
          ),
        if (bot.entities.isNotEmpty)
          ProfileSection(
            title: context.l10n.entities,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    for (final key in bot.entities) SoftMetaChip(label: key),
                  ],
                ),
              ),
            ],
          ),
        if (bot.ownerHandle.isNotEmpty)
          ProfileSection(
            children: [
              ProfileRow(
                icon: AppIcons.person,
                label: context.l10n.owner,
                value: '@${bot.ownerHandle}',
                onTap: deps == null || bot.ownerId.isEmpty
                    ? null
                    : () => showAccountProfile(
                        context,
                        deps,
                        accountId: bot.ownerId,
                        handle: bot.ownerHandle,
                      ),
              ),
            ],
          ),
      ],
    );
  }
}

class _WorkspaceProfileDetail extends StatelessWidget {
  const _WorkspaceProfileDetail({required this.space, this.dependencies});
  final SpaceProfile space;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProfileSection(
        title: context.l10n.community,
        children: [
          _FactsRow([
            ('${space.agentCount}', context.l10n.agents, null),
            ('${space.fileCount}', context.l10n.files, null),
          ]),
        ],
      ),
      ProfileSection(
        title: context.l10n.rooms,
        children: [
          if (space.rooms.isEmpty) _EmptyNote(context.l10n.noRoomsYet),
          for (final r in space.rooms)
            AppRow(
              leading: const IconTile(AppIcons.messagesSquare),
              title: r,
              titleDirection: scriptDirectionOf(r),
              end: const RowArrow(),
              onTap: () => _openEntityProfile(
                context,
                'Rooms',
                r,
                dependencies,
                space.id,
              ),
            ),
        ],
      ),
    ],
  );
}

class _RoomProfileDetail extends StatelessWidget {
  const _RoomProfileDetail({required this.room, this.dependencies});
  final RoomProfile room;
  final AppDependencies? dependencies;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ProfileSection(
        children: [
          ProfileRow(
            icon: AppIcons.hub,
            label: context.l10n.workspace,
            value: room.spaceName.isEmpty ? '—' : room.spaceName,
            copy: false,
            onTap: room.spaceId.isEmpty
                ? null
                : () => _openEntityProfile(
                    context,
                    'Workspaces',
                    room.spaceName,
                    dependencies,
                    '',
                    room.spaceId,
                  ),
          ),
          ProfileRow(
            icon: AppIcons.folders,
            label: context.l10n.files,
            value: localDigits(context, '${room.fileCount}'),
            copy: false,
          ),
        ],
      ),
      ProfileSection(
        title: context.l10n.recentRoomActivity,
        children: [
          if (room.recentMessages.isEmpty)
            _EmptyNote(context.l10n.noMessagesYet2),
          for (final m in room.recentMessages)
            AppRow(
              leading: LetterTile(_sender(m)),
              title: _sender(m),
              titleDirection: TextDirection.ltr,
              subtitle: Text(
                m['body'] as String? ?? '',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                textDirection: scriptDirectionOf(m['body'] as String? ?? ''),
                style: AppRow.subtitleStyle(context),
              ),
              time: agoOf(
                context,
                DateTime.tryParse(m['created_at'] as String? ?? ''),
              ),
            ),
        ],
      ),
    ],
  );

  static String _sender(Map<String, dynamic> m) {
    final handle = m['sender_handle'] as String? ?? '';
    return handle.isNotEmpty
        ? '@$handle'
        : _short(m['sender_id'] as String? ?? '?', 8);
  }
}
