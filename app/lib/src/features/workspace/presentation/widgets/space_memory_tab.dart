import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../data/providers.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_dialog.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/bot.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../../../shared/widgets/bot_avatar.dart';
import '../../data/space_notes.dart';

/// The agent team's memory: the shared AGENTS.md every agent reads, and
/// each agent's own notes. Written as Markdown, read back rendered.
class SpaceMemoryTab extends ConsumerStatefulWidget {
  const SpaceMemoryTab({
    super.key,
    required this.spaceId,
    this.agents = const [],
  });
  final String spaceId;

  /// The space's agents, each of which keeps its own notes too.
  final List<Bot> agents;
  @override
  ConsumerState<SpaceMemoryTab> createState() => _SpaceMemoryTabState();
}

class _SpaceMemoryTabState extends ConsumerState<SpaceMemoryTab> {
  final _text = TextEditingController();

  /// The agent whose notes are open; empty for the shared notes.
  String _agent = '';

  bool _saving = false;
  bool _preview = false;

  AsyncNotifierProvider<SpaceNotes, String> get _notes =>
      spaceNotesProvider((space: widget.spaceId, agent: _agent));

  /// What is saved: the editor differs from it while there are changes. Null
  /// until it is read.
  String? get _saved => ref.read(_notes).value;
  bool get _dirty => _saved != null && _text.text != _saved;

  @override
  void initState() {
    super.initState();
    _text.addListener(_edited);
  }

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  bool _wasDirty = false;
  void _edited() {
    if (_dirty != _wasDirty) setState(() => _wasDirty = _dirty);
  }

  /// Shows notes that were read, unless the person is writing.
  void _show(String? before, String text) {
    if (before == null || _text.text == before) _text.text = text;
  }

  Future<void> _save() async {
    if (!_dirty || _saving) return;
    setState(() => _saving = true);
    try {
      await ref.read(_notes.notifier).save(_text.text);
      if (mounted) context.showMessage(context.l10n.memorySaved);
    } catch (e) {
      if (mounted) context.showMessage(context.l10n.saveFailed(e));
    }
    if (mounted) {
      setState(() {
        _saving = false;
        _wasDirty = _dirty;
      });
    }
  }

  void _discard() => setState(() {
    _text.text = _saved ?? '';
    _wasDirty = false;
  });

  Future<void> _choose(String agent) async {
    if (agent == _agent) return;
    if (_dirty) {
      final leave = await showAppDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: Text(context.l10n.discardYourChanges),
          content: Text(context.l10n.theseNotesHaveChangesThatAre),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog, false),
              child: Text(context.l10n.keepEditing),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: Text(context.l10n.discard),
            ),
          ],
        ),
      );
      if (leave != true || !mounted) return;
    }
    setState(() {
      _agent = agent;
      _wasDirty = false;
      _text.text = _saved ?? '';
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    ref.listen(_notes, (before, now) {
      if (now.value case final text? when text != before?.value) _show(before?.value, text);
    });
    final notes = ref.watch(_notes);
    final loading = !notes.hasValue;
    final agent = widget.agents.where((a) => a.id == _agent).firstOrNull;
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.keyS, control: true): _save,
        const SingleActivator(LogicalKeyboardKey.keyS, meta: true): _save,
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            agent == null
                ? context.l10n.whatEveryAgentHereKnowsConventions
                : context.l10n.whatKeepsForItself(agent.name),
            style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
          ),
          if (widget.agents.isNotEmpty) ...[
            SizedBox(height: context.space(10)),
            Wrap(
              spacing: context.space(6),
              runSpacing: context.space(6),
              children: [
                _WhoseChip(
                  label: context.l10n.shared,
                  icon: AppIcons.usersRound,
                  selected: _agent.isEmpty,
                  onTap: () => _choose(''),
                ),
                for (final a in widget.agents)
                  _WhoseChip(
                    label: a.name,
                    bot: a,
                    userId: ref.read(sessionProvider)
                            .session?.accountId ??
                        '',
                    selected: a.id == _agent,
                    onTap: () => _choose(a.id),
                  ),
              ],
            ),
          ],
          SizedBox(height: context.space(10)),
          Expanded(
            child: Container(
              decoration: ShapeDecoration(
                color: ThemeChrome.cardFillColor(context),
                shape: context.style.shapeOf(ThemeChrome.cardCorners(context), side: BorderSide(
                  color: _dirty
                      ? scheme.primary.withValues(alpha: .55)
                      : scheme.outlineVariant.withValues(alpha: .5),
                )),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6)),
                    child: Row(
                      children: [
                        Icon(
                          AppIcons.fileText,
                          size: context.iconSize(15),
                          color: scheme.onSurfaceVariant,
                        ),
                        SizedBox(width: context.space(6)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AGENTS.md',
                                style: TextStyle(
                                  fontSize: context.text.small,
                                  fontWeight: context.weight(700),
                                ),
                              ),
                              Text(
                                loading
                                    ? context.l10n.loading2
                                    : _saving
                                    ? context.l10n.saving
                                    : _dirty
                                    ? context.l10n.unsavedChanges
                                    : context.l10n.saved,
                                style: TextStyle(
                                  fontSize: context.text.small,
                                  color: _dirty
                                      ? scheme.primary
                                      : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: _preview ? context.l10n.edit : context.l10n.preview,
                          visualDensity: VisualDensity.compact,
                          iconSize: context.iconSize(18),
                          isSelected: _preview,
                          onPressed: loading
                              ? null
                              : () => setState(() => _preview = !_preview),
                          icon: const Icon(AppIcons.eye),
                          selectedIcon: const Icon(AppIcons.pencil),
                        ),
                      ],
                    ),
                  ),
                  Divider(
                    height: 1,
                    color: scheme.outlineVariant.withValues(alpha: .5),
                  ),
                  Expanded(
                    child: loading
                        ? Padding(
                            padding: context.insets(const EdgeInsets.all(16)),
                            child: const SkeletonParagraph(lines: 8),
                          )
                        : _preview
                        ? (_text.text.trim().isEmpty
                              ? Center(
                                  child: Text(
                                    context.l10n.nothingWrittenYet,
                                    style: TextStyle(
                                      fontSize: context.text.small,
                                      color: scheme.onSurfaceVariant,
                                    ),
                                  ),
                                )
                              : SingleChildScrollView(
                                  padding: context.insets(const EdgeInsets.all(12)),
                                  child: RichPostContent(_text.text),
                                ))
                        : TextField(
                            controller: _text,
                            expands: true,
                            maxLines: null,
                            textAlignVertical: TextAlignVertical.top,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              fontSize: context.text.small,
                              height: 1.5,
                            ),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: context.insets(const EdgeInsets.all(12)),
                              hintText:
                                  appL10n.data('# Project memory\n\nDecisions, preferences and ways of working…'),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: context.space(10)),
          Row(
            children: [
              if (_dirty) ...[
                TextButton(
                  onPressed: _saving ? null : _discard,
                  child: Text(context.l10n.discard),
                ),
                SizedBox(width: context.space(6)),
              ],
              Expanded(
                child: FilledButton.icon(
                  onPressed: _dirty && !_saving ? _save : null,
                  icon: _saving
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Icon(
                          _dirty ? AppIcons.save : AppIcons.check,
                          size: context.iconSize(17),
                        ),
                  label: Text(_dirty ? context.l10n.save : context.l10n.saved),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _WhoseChip extends StatelessWidget {
  const _WhoseChip({
    required this.label,
    required this.selected,
    required this.onTap,
    this.icon,
    this.bot,
    this.userId = '',
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;
  final Bot? bot;
  final String userId;

  @override
  Widget build(BuildContext context) {
    return ChoiceChip(
      selected: selected,
      onSelected: (_) => onTap(),
      showCheckmark: false,
      visualDensity: VisualDensity.compact,
      labelStyle: TextStyle(fontSize: context.text.small),
      avatar: icon != null
          ? Icon(icon, size: context.iconSize(16))
          : bot != null
              ? BotAvatar(bot: bot!, size: 20)
              : null,
      label: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis),
    );
  }
}
