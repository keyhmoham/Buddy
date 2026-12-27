import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../design/theme/halo_ring_cache.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/quiet_list.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../design/widgets/soft_search_field.dart';
import '../../../../domain/models/bot.dart';
import '../../../../domain/models/profile.dart';
import '../../../../shared/widgets/avatar.dart';
import '../../../../design/customization/app_style.dart';
import '../../../../data/providers.dart';

/// What the person changed about a space; null is unchanged.
typedef SpaceEdit = ({String? name, String? description, bool? public});

/// Edits what a space is called, what it says of itself, and, for its owner,
/// who may find it.
class SpaceEditForm extends StatefulWidget {
  const SpaceEditForm({super.key, required this.space, required this.isOwner});
  final SpaceProfile space;
  final bool isOwner;

  @override
  State<SpaceEditForm> createState() => _SpaceEditFormState();
}

class _SpaceEditFormState extends State<SpaceEditForm> {
  late final _name = TextEditingController(text: widget.space.name);
  late final _description = TextEditingController(
    text: widget.space.description,
  );
  late bool _public = widget.space.public;

  @override
  void dispose() {
    _name.dispose();
    _description.dispose();
    super.dispose();
  }

  void _changed(String _) => setState(() {});

  /// What was changed, or null when it cannot be saved.
  SpaceEdit? get _edit {
    final s = widget.space;
    final name = _name.text.trim(), description = _description.text.trim();
    final SpaceEdit edit = (
      name: name == s.name ? null : name,
      description: description == s.description ? null : description,
      public: _public == s.public ? null : _public,
    );
    const SpaceEdit same = (name: null, description: null, public: null);
    return edit == same || name.isEmpty ? null : edit;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n, edit = _edit;
    return AppFormFrame(
      icon: AppIcons.pencil,
      title: l10n.workspaceSettings,
      submit: l10n.save,
      onSubmit: edit == null ? null : () => Navigator.pop(context, edit),
      children: [
        TextField(
          key: const ValueKey('edit-name'),
          controller: _name,
          onChanged: _changed,
          textCapitalization: TextCapitalization.sentences,
          decoration: InputDecoration(labelText: l10n.workspaceName),
        ),
        TextField(
          key: const ValueKey('edit-topic'),
          controller: _description,
          onChanged: _changed,
          minLines: 1,
          maxLines: 4,
          decoration: InputDecoration(labelText: l10n.description),
        ),
        ListCard(
          children: [
            QuietSwitchTile(
              icon: AppIcons.globe,
              label: l10n.publicWorkspace,
              subtitle: widget.isOwner
                  ? l10n.anyoneCanDiscoverAndJoinPrivate
                  : l10n.onlyTheWorkspaceOwnerCanChange,
              value: _public,
              onChanged: widget.isOwner
                  ? (on) => setState(() => _public = on)
                  : null,
            ),
          ],
        ),
      ],
    );
  }
}

/// Who is invited, and as what.
typedef SpaceInvite = ({AccountSummary account, String role});

/// Finds an account by its name and invites it.
class SpaceInviteForm extends ConsumerStatefulWidget {
  const SpaceInviteForm({super.key,});

  @override
  ConsumerState<SpaceInviteForm> createState() => _SpaceInviteFormState();
}

class _SpaceInviteFormState extends ConsumerState<SpaceInviteForm> {
  static const _roles = ['member', 'admin', 'guest'];

  final _query = TextEditingController();
  Timer? _wait;

  /// Null before anything was looked for, and while it is.
  List<AccountSummary>? _found;
  bool _searching = false;
  AccountSummary? _picked;
  int _role = 0;

  @override
  void dispose() {
    _wait?.cancel();
    _query.dispose();
    super.dispose();
  }

  void _changed(String text) {
    _wait?.cancel();
    setState(() {
      _found = _picked = null;
      _searching = text.trim().isNotEmpty;
    });
    if (!_searching) return;
    _wait = Timer(const Duration(milliseconds: 250), () => _search(text.trim()));
  }

  Future<void> _search(String text) async {
    List<AccountSummary> found = const [];
    try {
      found = await ref.read(buddyServiceProvider).searchUsers(text, limit: 8);
    } catch (_) {
      // Nobody is listed; typing on asks again.
    }
    if (!mounted || _query.text.trim() != text) return;
    setState(() {
      _found = found;
      _searching = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = context.l10n, picked = _picked, found = _found;
    return AppFormFrame(
      icon: AppIcons.userRoundPlus,
      title: l10n.inviteToWorkspace,
      submit: l10n.sendInvite,
      onSubmit: picked == null
          ? null
          : () => Navigator.pop<SpaceInvite>(context, (
              account: picked,
              role: _roles[_role],
            )),
      children: [
        SoftSearchField(
          controller: _query,
          autofocus: true,
          hintText: l10n.searchByHandle,
          onChanged: _changed,
        ),
        if (_searching) const SkeletonList(itemCount: 2),
        if (found != null)
          found.isEmpty
              ? Text(
                  l10n.notFound,
                  textAlign: TextAlign.center,
                  style: AppRow.subtitleStyle(context),
                )
              : ListCard(
                  children: [
                    for (final a in found)
                      AppRow(
                        leading: AppAvatar(
                          a.handle,
                          avatar: a.avatar,
                          identity: HaloRingCache.person(a.id),
                        ),
                        title: '@${a.handle}',
                        titleDirection: TextDirection.ltr,
                        end: a.id == picked?.id
                            ? Icon(
                                AppIcons.check,
                                color: context.palette.accentText,
                              )
                            : null,
                        onTap: () => setState(() => _picked = a),
                      ),
                  ],
                ),
        ChoiceChips(
          labels: [l10n.member, l10n.admin, l10n.dataLoose('guest')],
          selected: _role,
          onSelected: (i) => setState(() => _role = i),
        ),
      ],
    );
  }
}
