import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/app_dependencies.dart';
import '../../../shared/widgets/avatar.dart';

/// Result of the invite dialog.
class AccountInvite {
  const AccountInvite(
      {required this.id, required this.handle, this.role = 'member'});
  final String id;
  final String handle;
  final String role;
}

class InviteDialog extends StatefulWidget {
  const InviteDialog({required this.dependencies});
  final AppDependencies dependencies;
  @override
  State<InviteDialog> createState() => _InviteDialogState();
}

class _InviteDialogState extends State<InviteDialog> {
  final controller = TextEditingController();
  List<Map<String, dynamic>> _results = const [];
  bool _searching = false;
  String? _inviteeId;
  String _role = 'member';

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  Future<void> _search(String query) async {
    if (query.trim().isEmpty) {
      setState(() => _results = const []);
      return;
    }
    setState(() => _searching = true);
    try {
      final users =
          await widget.dependencies.service.searchUsers(query.trim(), limit: 8);
      if (!mounted) return;
      setState(() {
        _results = users
            .map((u) => {'id': u.id, 'handle': u.handle, 'avatar': u.avatar})
            .toList();
        _searching = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() => _searching = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(context.l10n.inviteToWorkspace),
      content: SizedBox(
        width: 380,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
            controller: controller,
            autofocus: true,
            onChanged: _search,
            decoration: InputDecoration(
                labelText: context.l10n.searchByHandle,
                prefixIcon: const Icon(AppIcons.search)),
          ),
          SizedBox(height: context.space(14)),
          if (_searching)
            const SkeletonList(itemCount: 2, padding: EdgeInsets.zero)
          else if (_results.isNotEmpty)
            ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 180),
                child: ListView(shrinkWrap: true, children: [
                  for (final user in _results)
                    RadioListTile<String>(
                      dense: true,
                      value: user['id'] as String,
                      groupValue: _inviteeId,
                      onChanged: (v) => setState(() => _inviteeId = v),
                      title: Text('@${user['handle']}',
                          style: TextStyle(fontSize: context.text.label)),
                      secondary: AppAvatar(
                          '${user['handle'] ?? '?'}'.isEmpty
                              ? '?'
                              : '${user['handle']}'[0].toUpperCase(),
                          color: Theme.of(context).colorScheme.primary,
                          radius: 14,
                          avatar: '${user['avatar'] ?? ''}',
                          identity: '${user['id'] ?? ''}'),
                    ),
                ])),
          SizedBox(height: context.space(6)),
          Wrap(
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: context.space(8),
            runSpacing: context.space(8),
            children: [
              Text(appL10n.data('Role: '), style: TextStyle(fontSize: context.text.small)),
              for (final role in const ['member', 'admin', 'guest'])
                ChoiceChip(
                  label: Text(role, style: TextStyle(fontSize: context.text.small)),
                  selected: _role == role,
                  onSelected: (_) => setState(() => _role = role),
                ),
            ],
          ),
        ]),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: _inviteeId == null
              ? null
              : () {
                  final user = _results.firstWhere((u) => u['id'] == _inviteeId,
                      orElse: () => const {});
                  Navigator.pop(
                      context,
                      AccountInvite(
                          id: _inviteeId!,
                          handle: user['handle'] as String? ?? '',
                          role: _role));
                },
          child: Text(context.l10n.sendInvite),
        ),
      ],
    );
  }
}

class _PromptDialog extends StatefulWidget {
  const _PromptDialog({
    required this.title,
    required this.label,
    required this.confirmLabel,
  });
  final String title;
  final String label;
  final String confirmLabel;
  @override
  State<_PromptDialog> createState() => _PromptDialogState();
}

class _PromptDialogState extends State<_PromptDialog> {
  final controller = TextEditingController();
  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: SizedBox(
        width: 360,
        child: TextField(
          controller: controller,
          autofocus: true,
          onSubmitted: (v) {
            if (v.trim().isNotEmpty) Navigator.pop(context, v.trim());
          },
          decoration: InputDecoration(labelText: widget.label),
        ),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(context.l10n.cancel)),
        FilledButton(
          onPressed: () {
            final v = controller.text.trim();
            if (v.isNotEmpty) Navigator.pop(context, v);
          },
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}
