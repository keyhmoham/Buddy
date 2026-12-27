import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/l10n.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_dialog.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/widgets/avatar.dart';
import 'admin_cards.dart';
import 'admin_table.dart';
import 'admin_widgets.dart';

/// Admin: what people asked their Buddy / chat assistant.
Widget adminAILogPage() => const _Padded(_AILogPage());

/// Admin: site email templates + preview.
Widget adminEmailTemplatesPage() =>
    const _Padded(_EmailTemplatesPage());

class _Padded extends StatelessWidget {
  const _Padded(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gutter = context.space(MediaQuery.sizeOf(context).width < 600 ? 16 : 28);
    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, context.space(8), gutter, context.space(48)),
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: child,
        ),
      ],
    );
  }
}

class _AILogPage extends ConsumerStatefulWidget {
  const _AILogPage();
  @override
  ConsumerState<_AILogPage> createState() => _AILogPageState();
}

class _AILogPageState extends ConsumerState<_AILogPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _rows = const [];
  final _q = TextEditingController();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(buddyServiceProvider).adminAILog(body: {
        if (_q.text.trim().isNotEmpty) 'q': _q.text.trim(),
        'limit': 50,
      });
      if (!mounted) return;
      final rows = res['rows'];
      setState(() {
        _rows = rows is List
            ? [
                for (final r in rows)
                  if (r is Map) r.cast<String, dynamic>(),
              ]
            : const [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  void _open(Map<String, dynamic> r) {
    showAppDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: AdminText(context.l10n.aiLogEntry),
        content: SizedBox(
          width: 520,
          child: SingleChildScrollView(
            child: SelectableText(
              context.l10n.promptAnswer("${r['prompt'] ?? ''}", "${r['answer'] ?? r['result'] ?? ''}"),
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: AdminText(context.l10n.close),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        AdminSearchField(
          controller: _q,
          hint: context.l10n.searchPromptOrAnswer,
          onChanged: (_) => setState(() {}),
          trailing: IconButton.filledTonal(
            tooltip: context.l10n.search2,
            onPressed: _loading ? null : _load,
            icon: const Icon(AppIcons.search),
          ),
        ),
        SizedBox(height: context.space(16)),
        if (_loading && _rows.isEmpty)
          const SkeletonList(itemCount: 5)
        else if (_error != null)
          AdminEmptyState(
            context.l10n.couldNotLoadAiLog,
            _error!,
            icon: AppIcons.cloudOff,
          )
        else if (_rows.isEmpty)
          AdminEmptyState(
            context.l10n.noAiLogRows,
            context.l10n.questionsPeopleAskTheirBuddyAppear,
            icon: AppIcons.scrollText,
          )
        else
          AdminSectionCard(
            title: context.l10n.recentAiActivity,
            icon: AppIcons.scrollText,
            subtitle: context.l10n.mostRecentEntries(_rows.length),
            trailing: IconButton(
              tooltip: context.l10n.refresh,
              onPressed: _loading ? null : _load,
              icon: const Icon(AppIcons.refreshCw),
            ),
            child: Column(
              children: [
                for (final r in _rows)
                  ListTile(
                    contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
                    leading: AppAvatar(
                      '${r['handle'] ?? r['kind'] ?? 'AI'}', size: 36,
                      icon: AppIcons.spark),
                    title: AdminText(
                      '${r['prompt'] ?? r['plan'] ?? 'Ask'}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    subtitle: AdminText(
                      [
                        if ('${r['handle'] ?? ''}'.isNotEmpty)
                          '@${r['handle']}',
                        if ('${r['kind'] ?? ''}'.isNotEmpty) '${r['kind']}',
                        if ('${r['created_at'] ?? ''}'.isNotEmpty)
                          '${r['created_at']}',
                      ].join(' · '),
                    ),
                    trailing: AdminStatusPill('${r['status'] ?? ''}'),
                    onTap: () => _open(r),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

class _EmailTemplatesPage extends ConsumerStatefulWidget {
  const _EmailTemplatesPage();
  @override
  ConsumerState<_EmailTemplatesPage> createState() => _EmailTemplatesPageState();
}

class _EmailTemplatesPageState extends ConsumerState<_EmailTemplatesPage> {
  bool _loading = true;
  String? _error;
  List<Map<String, dynamic>> _templates = const [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final res = await ref.read(buddyServiceProvider).emailTemplates();
      if (!mounted) return;
      final t = res['templates'];
      setState(() {
        _templates = t is List
            ? [
                for (final row in t)
                  if (row is Map) row.cast<String, dynamic>(),
              ]
            : const [];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = '$e';
        _loading = false;
      });
    }
  }

  Future<void> _previewTemplate(String key, String title) async {
    try {
      final res = await ref.read(buddyServiceProvider).emailPreview(key);
      if (!mounted) return;
      final body =
          '${res['subject'] ?? key}\n\n${res['html'] ?? res['text'] ?? res['body'] ?? res}';
      await showAppDialog<void>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: AdminText(title),
          content: SizedBox(
            width: 560,
            child: SingleChildScrollView(
              child: SelectableText(
                body,
                style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small),
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: AdminText(context.l10n.close),
            ),
          ],
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: AdminText('$e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const SkeletonList(itemCount: 4);
    if (_error != null) {
      return AdminEmptyState(
        context.l10n.couldNotLoadTemplates,
        _error!,
        icon: AppIcons.cloudOff,
      );
    }
    return AdminSectionCard(
      title: context.l10n.emailTemplates,
      icon: AppIcons.mail,
      subtitle: context.l10n.siteEmailsTheNodeMaySend,
      trailing: IconButton(
        tooltip: context.l10n.refresh,
        onPressed: _load,
        icon: const Icon(AppIcons.refreshCw),
      ),
      child: _templates.isEmpty
          ? AdminEmptyState(
              context.l10n.noTemplatesConfigured,
              context.l10n.whenTheNodeRegistersSiteEmails,
              icon: AppIcons.mail,
            )
          : Column(
              children: [
                for (final t in _templates)
                  ListTile(
                    contentPadding: context.insets(const EdgeInsets.symmetric(vertical: 4)),
                    leading: AppAvatar(
                      '${t['name'] ?? t['key'] ?? 'Email'}', size: 36,
                      icon: AppIcons.mailCheck),
                    title: AdminText(
                      '${t['name'] ?? t['key'] ?? 'Email'}',
                      style: TextStyle(fontWeight: context.weight(700)),
                    ),
                    subtitle: AdminText(
                      '${t['description'] ?? (t['content'] is Map ? (t['content'] as Map)['subject'] : '')}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: FilledButton.tonal(
                      onPressed: () => _previewTemplate(
                        '${t['key'] ?? ''}',
                        '${t['name'] ?? t['key'] ?? 'Preview'}',
                      ),
                      child: AdminText(context.l10n.preview),
                    ),
                  ),
              ],
            ),
    );
  }
}
