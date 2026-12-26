import 'package:flutter/material.dart';

import '../../core/l10n/inline_text.dart';
import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/widgets/app_menu.dart';
import '../../design/widgets/page_metrics.dart';
import '../../design/widgets/page_parts.dart';
import '../../design/widgets/row_parts.dart';
import '../../design/widgets/sky_ui.dart';
import '../../design/widgets/soft_search_field.dart';
import 'profile_view.dart';

/// Someone in a group, a channel, a space or a room.
class ProfileMember {
  const ProfileMember({
    required this.id,
    required this.name,
    required this.avatar,
    this.me = false,
    this.pending = false,
    this.role = '',
    this.onTap,
    this.commands = const [],
  });
  final String id;
  final String name;
  final Widget avatar;
  final bool me;

  /// Only invited so far.
  final bool pending;

  /// What they are here when it is more than a member, in words.
  final String role;
  final VoidCallback? onTap;

  /// What the reader may do about them; empty when nothing.
  final List<ProfileCommand> commands;
}

/// The members of a profile, with a search over them when there are many.
class ProfileMembers extends StatelessWidget {
  const ProfileMembers({
    super.key,
    required this.members,
    this.search,
    this.onSearch,
    this.onSubmit,
    this.searching = false,
    this.note = '',
    this.more = '',
    this.onMore,
  });

  final List<ProfileMember> members;

  /// Null in a group small enough to see at a glance.
  final TextEditingController? search;
  final ValueChanged<String>? onSearch;
  final VoidCallback? onSubmit;

  /// More are being looked for on the network.
  final bool searching;

  /// Under the members: that not all are listed, or that nobody was found.
  final String note;

  /// The button that looks for more.
  final String more;
  final VoidCallback? onMore;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      SectionTitle(inlineText(context, 'Members', 'اعضا')),
      if (search != null)
        Padding(
          padding: context.insets(const EdgeInsets.only(bottom: 8)),
          child: SoftSearchField(
            key: const ValueKey('member-search'),
            controller: search!,
            textInputAction: TextInputAction.search,
            hintText: inlineText(context, 'Search members', 'جستجوی اعضا'),
            onChanged: onSearch,
            onSubmitted: (_) => onSubmit?.call(),
          ),
        ),
      if (members.isNotEmpty)
        ListCard(children: [for (final m in members) _Row(m)]),
      if (searching)
        Padding(
          padding: context.insets(const EdgeInsets.all(16)),
          child: const Center(
            child: SizedBox.square(
              dimension: 20,
              child: CircularProgressIndicator(strokeWidth: 2),
            ),
          ),
        ),
      if (note.isNotEmpty) ProfileNote(note, key: const ValueKey('members-note')),
      if (onMore != null)
        Center(
          child: TextButton(
            key: const ValueKey('members-more'),
            onPressed: onMore,
            child: Text(more),
          ),
        ),
    ],
  );
}

class _Row extends StatelessWidget {
  _Row(this.member) : super(key: ValueKey('member-${member.id}'));
  final ProfileMember member;

  Future<void> _menu(BuildContext context) async {
    final picked = await showButtonMenu<ProfileCommand>(context, [
      for (final c in member.commands)
        PopupMenuItem(
          key: ValueKey(c.id),
          value: c,
          enabled: c.onTap != null,
          child: menuItem(c, c.icon, c.label, danger: c.danger).child,
        ),
    ]);
    if (context.mounted) picked?.onTap?.call(context);
  }

  @override
  Widget build(BuildContext context) {
    final m = member;
    final menu = m.commands.isEmpty ? null : () => _menu(context);
    return AppRow(
      leading: m.avatar,
      title: m.me
          ? inlineText(context, '${m.name} (you)', '${m.name} (شما)')
          : m.name,
      subtitle: m.pending
          ? Text(context.l10n.invited, style: AppRow.subtitleStyle(context))
          : null,
      mark: m.role.isEmpty ? null : SoftMetaChip(label: m.role),
      end: menu == null
          ? null
          : Builder(
              builder: (button) => RoundAction(
                key: ValueKey('member-menu-${m.id}'),
                tooltip: context.l10n.more,
                icon: AppIcons.moreHorizontal,
                onPressed: () => _menu(button),
              ),
            ),
      onTap: m.onTap,
      onLongPress: menu,
    );
  }
}

/// A quiet line on a profile, in the middle: what is not known, or not listed.
class ProfileNote extends StatelessWidget {
  const ProfileNote(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(
      const EdgeInsets.symmetric(horizontal: 4, vertical: 12),
    ),
    child: Text(
      localDigits(context, text),
      textAlign: TextAlign.center,
      style: AppRow.subtitleStyle(context),
    ),
  );
}

/// "3 members", in the page's language.
String memberCount(BuildContext context, int count) => localDigits(
  context,
  inlineText(context, '$count ${count == 1 ? 'member' : 'members'}', '$count عضو'),
);
