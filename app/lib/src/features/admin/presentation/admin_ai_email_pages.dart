import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/l10n/inline_text.dart';
import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../data/providers.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/copy_box.dart';
import '../../../design/widgets/skeleton.dart';
import '../../../shared/console/console_cards.dart';
import '../../../shared/console/console_rows.dart';
import '../../../shared/console/console_table.dart';
import '../../../shared/console/console_text.dart';
import '../../../shared/widgets/avatar.dart';
import '../../files/presentation/html_preview/html_preview.dart';
import '../data/admin_reads.dart';
import '../../../design/widgets/corner_clip.dart';

/// Admin: what people asked their Buddy / chat assistant.
Widget adminAILogPage() => const _Padded(_AILogPage());

/// Admin: site email templates + preview.
Widget adminEmailTemplatesPage() => const _Padded(_EmailTemplatesPage());

class _Padded extends StatelessWidget {
  const _Padded(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final gutter = context.space(MediaQuery.sizeOf(context).width < 600 ? 16 : 28);
    return ListView(
      padding: EdgeInsets.fromLTRB(gutter, context.space(8), gutter, context.space(48)),
      children: [ConstrainedBox(constraints: const BoxConstraints(maxWidth: 960), child: child)],
    );
  }
}

class _AILogPage extends ConsumerStatefulWidget {
  const _AILogPage();
  @override
  ConsumerState<_AILogPage> createState() => _AILogPageState();
}

class _AILogPageState extends ConsumerState<_AILogPage> {
  final _q = TextEditingController();

  /// The words that were looked for.
  String _words = '';

  @override
  void dispose() {
    _q.dispose();
    super.dispose();
  }

  void _look() {
    ref.invalidate(adminAILogProvider);
    setState(() => _words = _q.text.trim());
  }

  void _open(Map<String, dynamic> r) {
    showNote(
      context,
      title: context.l10n.aiLogEntry,
      maxWidth: 680,
      children: [
        CopyBox('${r['prompt'] ?? ''}', label: context.l10n.prompt, code: false),
        CopyBox('${r['answer'] ?? r['result'] ?? ''}', label: context.l10n.answer3, code: false),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(adminAILogProvider(_words));
    final rows = read.value ?? const <Map<String, dynamic>>[];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        ConsoleSearchField(
          controller: _q,
          hint: context.l10n.searchPromptOrAnswer,
          onChanged: (_) => setState(() {}),
          trailing: IconButton.filledTonal(
            tooltip: context.l10n.search2,
            onPressed: read.isLoading ? null : _look,
            icon: const Icon(AppIcons.search),
          ),
        ),
        SizedBox(height: context.space(16)),
        if (read.isLoading && rows.isEmpty)
          const SkeletonList(itemCount: 5)
        else if (read.error case final error?)
          ConsoleEmpty(context.l10n.couldNotLoadAiLog, errorText(error), icon: AppIcons.cloudOff)
        else if (rows.isEmpty)
          ConsoleEmpty(
            context.l10n.noAiLogRows,
            context.l10n.questionsPeopleAskTheirBuddyAppear,
            icon: AppIcons.scrollText,
          )
        else
          ConsoleSection(
            title: context.l10n.recentAiActivity,
            subtitle: context.l10n.mostRecentEntries(rows.length),
            trailing: IconButton(
              tooltip: context.l10n.refresh,
              onPressed: read.isLoading ? null : _look,
              icon: const Icon(AppIcons.refreshCw),
            ),
            child: Column(
              children: [
                for (final r in rows)
                  ConsoleRow(
                    leading: AppAvatar('${r['handle'] ?? r['kind'] ?? 'AI'}', size: 36, icon: AppIcons.spark),
                    title: '${r['prompt'] ?? r['plan'] ?? 'Ask'}',
                    subtitle: [
                      if ('${r['handle'] ?? ''}'.isNotEmpty) atName(r['handle']),
                      if ('${r['kind'] ?? ''}'.isNotEmpty) '${r['kind']}',
                      if ('${r['created_at'] ?? ''}'.isNotEmpty) '${r['created_at']}',
                    ].join(' · '),
                    status: '${r['status'] ?? ''}',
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
  Future<void> _previewTemplate(String key, String title) async {
    try {
      final res = await ref.read(buddyServiceProvider).emailPreview(key);
      if (!mounted) return;
      final subject = '${res['subject'] ?? key}';
      final html = '${res['html'] ?? ''}';
      final rendered = html.trim().isNotEmpty && htmlPreviewSupported;
      // Real emails are web pages: draw the HTML (locked: no network, no forms) and fall back to
      // the raw text only where a web view is not available.
      final children = rendered
          ? <Widget>[
              Text(subject, style: TextStyle(fontWeight: context.weight(600))),
              SizedBox(height: context.space(12)),
              CornerClip(
                corners: context.corners(12),
                child: SizedBox(
                  height: (MediaQuery.sizeOf(context).height * 0.6).clamp(280.0, 720.0),
                  child: htmlPreview(key: ValueKey('email-$key'), html: lockedHtml(html), locked: true),
                ),
              ),
            ]
          : <Widget>[CopyBox('$subject\n\n${res['text'] ?? res['body'] ?? html}')];
      await showNote(context, title: context.l10n.data(title), maxWidth: 680, children: children);
    } catch (e) {
      tell(errorText(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final read = ref.watch(emailTemplatesProvider);
    if (read.isLoading) return const SkeletonList(itemCount: 4);
    if (!read.hasValue) {
      return ConsoleEmpty(context.l10n.couldNotLoadTemplates, errorText(read.error!), icon: AppIcons.cloudOff);
    }
    final templates = read.requireValue;
    return ConsoleList(
      title: context.l10n.emailTemplates,
      subtitle: context.l10n.siteEmailsTheNodeMaySend,
      trailing: IconButton(
        tooltip: context.l10n.refresh,
        onPressed: () => ref.invalidate(emailTemplatesProvider),
        icon: const Icon(AppIcons.refreshCw),
      ),
      rows: [
        for (final t in templates)
          ConsoleRow(
            leading: AppAvatar('${t['name'] ?? t['key'] ?? 'Email'}', size: 36, icon: AppIcons.mailCheck),
            title: '${t['name'] ?? t['key'] ?? 'Email'}',
            subtitle: '${t['description'] ?? (t['content'] is Map ? (t['content'] as Map)['subject'] : '')}',
            end: FilledButton.tonal(
              onPressed: () => _previewTemplate('${t['key'] ?? ''}', '${t['name'] ?? t['key'] ?? 'Preview'}'),
              child: ConsoleText(context.l10n.preview),
            ),
          ),
      ],
      empty: context.l10n.noTemplatesConfigured,
      emptyText: context.l10n.whenTheNodeRegistersSiteEmails,
      emptyIcon: AppIcons.mail,
    );
  }
}
