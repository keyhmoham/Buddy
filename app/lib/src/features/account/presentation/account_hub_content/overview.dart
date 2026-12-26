part of '../account_hub_content.dart';

/// Overview.
mixin _AccountHubContentOverview on _AccountHubContentBase {
  // ---------------------------------------------------- settings: account

  Widget _accountGroups() {
    final me = asJsonMap(widget.results['auth.me']);
    final config = asJsonMap(widget.results['auth.config']);
    final verified = me['email_verified'] == true;
    final providers = asJsonList(config['providers']).join(', ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SettingsGroup(
          caption: context.l10n.identity,
          children: [
            SettingsInfoRow(
              label: context.l10n.username,
              value: '@${me['handle'] ?? '—'}',
            ),
            SettingsInfoRow(label: context.l10n.email, value: '${me['email'] ?? ''}'),
            SettingsInfoRow(
              label: context.l10n.emailStatus,
              trailing: SettingsPill(
                verified ? context.l10n.verified : context.l10n.notVerified,
                icon: verified
                    ? AppIcons.circleCheck
                    : AppIcons.circleAlert,
                color: verified
                    ? AppColors.successOf(context)
                    : AppColors.warningOf(context),
              ),
            ),
            if (providers.isNotEmpty)
              SettingsInfoRow(label: context.l10n.signInMethod, value: providers),
          ],
        ),
        SettingsGroup(
          caption: context.l10n.manage,
          children: [
            if (!verified)
              QuietTile(
                icon: AppIcons.mail,
                label: context.l10n.sendVerificationEmail,
                subtitle:
                    context.l10n.confirmThatEmailIsYours('${me['email'] ?? context.l10n.yourEmail}'),
                onTap: () =>
                    widget.onAction('auth', 'send_verification', const {}),
              ),
            QuietTile(
              icon: AppIcons.person,
              label: context.l10n.editIdentity,
              subtitle: context.l10n.usernameAndEmail,
              onTap: () => widget.onAction('auth', 'profile_update', {
                '_mode': 'identity',
                'handle': me['handle'],
                'email': me['email'],
              }),
            ),
            QuietTile(
              icon: AppIcons.rectangleEllipsis,
              label: context.l10n.changePassword,
              onTap: () => widget.onAction('auth', 'profile_update', const {
                '_mode': 'password',
              }),
            ),
          ],
        ),
        if (widget.notificationsSupported)
          SettingsGroup(
            caption: context.l10n.pushNotifications,
            footer:
                context.l10n.keepsProjectInvitationsDirectMessagesAnd,
            children: [
              QuietTile(
                icon: AppIcons.bellRing,
                label: context.l10n.enableOnThisDevice,
                onTap: () => widget.onNotifications(true),
              ),
              QuietTile(
                icon: AppIcons.bellOff,
                label: context.l10n.disableOnThisDevice,
                onTap: () => widget.onNotifications(false),
              ),
            ],
          ),
        SettingsGroup(
          caption: context.l10n.dangerZone,
          footer:
              context.l10n.permanentlyDeletesYourIdentityProjectsOwned,
          children: [
            QuietTile(
              icon: AppIcons.trash2,
              label: context.l10n.deleteAccount,
              danger: true,
              onTap: () => widget.onAction('auth', 'account_delete', {
                'confirmation': 'DELETE',
              }),
            ),
          ],
        ),
      ],
    );
  }

  /// The wallet's header: the balance first, what a person can do about it
  /// second, the lifetime figures last.
  @override
  Widget _balanceCard({
    required dynamic balance,
    required dynamic locked,
    required dynamic bought,
    required dynamic spent,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final bale = widget.balePay.canBuy && widget.onBalePay != null;
    final value = asJsonNum(balance);
    final credits = ledgerToCredits(value);
    final whole = credits.floor();
    // The cents of a credit, only when there are some: "3,048" is calmer than "3048.0041".
    final fraction = balance == null || credits == whole
        ? ''
        : compactDecimal(credits - whole).replaceFirst('0', '');

    Widget action(IconData icon, String label, VoidCallback? onTap, {required bool primary, Key? key}) {
      final child = Text(label, maxLines: 1, overflow: TextOverflow.ellipsis);
      final i = Icon(icon, size: context.iconSize(18));
      return primary
          ? FilledButton.icon(key: key, onPressed: onTap, icon: i, label: child)
          : FilledButton.tonalIcon(key: key, onPressed: onTap, icon: i, label: child);
    }

    final addCredits = action(
      AppIcons.creditCard,
      context.l10n.addCredits,
      () => widget.onAction('finance', 'purchase_confirm', const {}),
      primary: !bale,
      key: const Key('wallet-add-credits'),
    );
    final payWithBale = bale
        ? action(
            AppIcons.banknote,
            context.l10n.buyWithBale,
            widget.onBalePay,
            primary: true,
            key: const Key('wallet-bale-pay'),
          )
        : null;

    Widget stat(IconData icon, String label, dynamic v) => Expanded(
      child: Column(
        children: [
          Icon(icon, size: context.iconSize(16), color: scheme.onSurfaceVariant),
          SizedBox(height: context.space(4)),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              v == null ? '—' : groupDigits(ledgerToCredits(asJsonNum(v)).floor()),
              style: TextStyle(fontSize: context.text.body, fontWeight: context.weight(700)),
            ),
          ),
          SizedBox(height: context.space(2)),
          Text(
            label,
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
        ],
      ),
    );

    final divider = SizedBox(
      height: 36,
      child: VerticalDivider(
        width: 1,
        color: scheme.outlineVariant.withValues(alpha: .6),
      ),
    );

    return SoftCard(
      wash: true,
      padding: context.insets(const EdgeInsets.all(AppSpacing.md + 2)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          EyebrowLabel(context.l10n.availableBalance),
          const SizedBox(height: AppSpacing.xs + 2),
          Row(
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              Flexible(
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: AlignmentDirectional.centerStart,
                  child: Text.rich(
                    key: const Key('wallet-balance'),
                    TextSpan(
                      children: [
                        TextSpan(
                          text: balance == null ? '—' : groupDigits(whole),
                          style: TextStyle(
                            fontSize: 38,
                            fontWeight: context.weight(700),
                            letterSpacing: -1,
                          ),
                        ),
                        if (fraction.isNotEmpty)
                          TextSpan(
                            text: fraction,
                            style: TextStyle(
                              fontSize: context.text.heading,
                              fontWeight: context.weight(700),
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                      ],
                    ),
                    maxLines: 1,
                  ),
                ),
              ),
              SizedBox(width: context.space(6)),
              Text(
                context.l10n.data(whole == 1 && fraction.isEmpty ? 'credit' : 'credits'),
                style: TextStyle(
                  fontSize: context.text.body,
                  fontWeight: context.weight(700),
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ),
          Text(
            balance == null ? '' : '≈ ${usd(balance)}',
            style: TextStyle(color: scheme.onSurfaceVariant),
          ),
          SizedBox(height: context.space(AppSpacing.md)),
          // Side by side where there is room; stacked, full width, on a narrow phone.
          LayoutBuilder(
            builder: (context, box) {
              if (payWithBale == null) {
                return SizedBox(width: double.infinity, child: addCredits);
              }
              if (box.maxWidth < 330) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    payWithBale,
                    SizedBox(height: context.space(AppSpacing.sm)),
                    addCredits,
                  ],
                );
              }
              return Row(
                children: [
                  Expanded(child: payWithBale),
                  SizedBox(width: context.space(AppSpacing.sm)),
                  Expanded(child: addCredits),
                ],
              );
            },
          ),
          SizedBox(height: context.space(AppSpacing.md)),
          Container(
            padding: context.insets(const EdgeInsets.symmetric(vertical: AppSpacing.sm + 2)),
            decoration: BoxDecoration(
              color: scheme.surface.withValues(alpha: .55),
              borderRadius: context.corners(AppShape.inner),
              border: Border.fromBorderSide(
                context.style.line(ShapeProps.cardLine),
              ),
            ),
            child: Row(
              children: [
                stat(AppIcons.lock, context.l10n.locked, locked),
                divider,
                stat(AppIcons.shoppingBag, context.l10n.bought, bought),
                divider,
                stat(AppIcons.flame, context.l10n.spent, spent),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _invitations() {
    final response = asJsonMap(widget.results['spaces.invitations_list']);
    final rows = asJsonMaps(response['invitations']);
    if (rows.isEmpty)
      return AdminEmptyState(
        context.l10n.noInvitations,
        context.l10n.newProjectInvitationsWillAppearHere,
        icon: AppIcons.mailCheck,
      );
    return Column(
      children: [
        for (final invite in rows)
          Padding(
            padding: context.insets(const EdgeInsets.only(bottom: 10)),
            child: SoftCard(
              padding: context.insets(const EdgeInsets.all(AppSpacing.sm + 2)),
              child: Row(
                children: [
                  Builder(
                    builder: (context) {
                      const radius = 20.0;
                      final size = radius * 2;
                      final corners = context.avatarBorderRadius(size);
                      final picture = Avatars.of(invite['space_avatar']);
                      return HaloRing(
                        borderRadius: corners,
                        child: AvatarFace(
                          size: size,
                          borderRadius: corners,
                          backgroundColor: ThemeRoles.wellFill(context),
                          foregroundImage: picture,
                          onImageError: picture == null ? null : (_, __) {},
                          child: Icon(
                            AppIcons.folderSymlink,
                            color: ThemeRoles.wellInk(context),
                          ),
                        ),
                      );
                    },
                  ),
                  SizedBox(width: context.space(AppSpacing.sm)),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '${asJsonMap(invite['space'])['name'] ?? invite['space_name'] ?? 'Project invitation'}',
                          style: TextStyle(fontWeight: context.weight(700)),
                        ),
                        Text(
                          context.l10n.invitedByWhoOnDate('${invite['inviter_handle'] ?? asJsonMap(invite['inviter'])['handle'] ?? context.l10n.aTeammate}', '${accountDate(invite['created_at'])}'),
                          style: TextStyle(
                            fontSize: context.text.small,
                            color: Theme.of(
                              context,
                            ).colorScheme.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Wrap(
                    spacing: context.space(8),
                    children: [
                      OutlinedButton(
                        onPressed: () => widget.onAction(
                          'spaces',
                          'invitation_decline',
                          {'invitation': invite['id']},
                        ),
                        child: Text(context.l10n.decline),
                      ),
                      FilledButton(
                        onPressed: () => widget.onAction(
                          'spaces',
                          'invitation_accept',
                          {'invitation': invite['id']},
                        ),
                        child: Text(context.l10n.accept),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _account() {
    final me = asJsonMap(widget.results['auth.me']);
    final config = asJsonMap(widget.results['auth.config']);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        AdminSectionCard(
          title: context.l10n.signInIdentity,
          child: Column(
            children: [
              AdminKeyValue(context.l10n.username, '@${me['handle'] ?? '—'}'),
              AdminKeyValue(context.l10n.email, '${me['email'] ?? '—'}'),
              AdminKeyValue(
                context.l10n.emailStatus,
                me['email_verified'] == true ? appL10n.data('Verified') : appL10n.data('Not verified'),
              ),
              AdminKeyValue(
                context.l10n.authentication,
                asJsonList(config['providers']).join(', '),
              ),
              if (me['email_verified'] != true)
                Align(
                  alignment: AlignmentDirectional.centerEnd,
                  child: TextButton(
                    onPressed: () =>
                        widget.onAction('auth', 'send_verification', const {}),
                    child: Text(context.l10n.sendVerificationEmail),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: context.space(18)),
        AdminSectionCard(
          title: context.l10n.profileAndPassword,
          child: Wrap(
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              OutlinedButton.icon(
                onPressed: () => widget.onAction('auth', 'profile_update', {
                  '_mode': 'identity',
                  'handle': me['handle'],
                  'email': me['email'],
                }),
                icon: Icon(AppIcons.person, size: context.iconSize(17)),
                label: Text(context.l10n.editIdentity),
              ),
              OutlinedButton.icon(
                onPressed: () => widget.onAction(
                  'auth',
                  'profile_update',
                  const {'_mode': 'password'},
                ),
                icon: Icon(AppIcons.rectangleEllipsis, size: context.iconSize(17)),
                label: Text(context.l10n.changePassword),
              ),
            ],
          ),
        ),
        if (widget.notificationsSupported) ...[
          SizedBox(height: context.space(18)),
          AdminSectionCard(
            title: context.l10n.notifications,
            subtitle:
                context.l10n.keepProjectInvitationsDirectMessagesAnd,
            child: Wrap(
              spacing: context.space(8),
              children: [
                FilledButton.tonal(
                  onPressed: () => widget.onNotifications(true),
                  child: Text(context.l10n.enableNotifications),
                ),
                OutlinedButton(
                  onPressed: () => widget.onNotifications(false),
                  child: Text(context.l10n.disable),
                ),
              ],
            ),
          ),
        ],
        SizedBox(height: context.space(18)),
        AdminSectionCard(
          title: context.l10n.dangerZone,
          subtitle:
              context.l10n.permanentlyDeleteYourIdentityProjectsOwned,
          child: Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.dangerOf(context),
              ),
              onPressed: () => widget.onAction('auth', 'account_delete', {
                'confirmation': 'DELETE',
              }),
              icon: const Icon(AppIcons.trash2),
              label: Text(context.l10n.deleteAccount),
            ),
          ),
        ),
      ],
    );
  }
}
