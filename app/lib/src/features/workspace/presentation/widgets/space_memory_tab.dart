import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/l10n/l10n.dart';
import '../../../../core/utils/context_extensions.dart';
import '../../../../core/utils/error_text.dart';
import '../../../../design/theme/theme_chrome.dart';
import '../../../../design/tokens/app_icons.dart';
import '../../../../design/widgets/app_form.dart';
import '../../../../design/widgets/page_parts.dart';
import '../../../../design/widgets/row_parts.dart';
import '../../../../design/widgets/skeleton.dart';
import '../../../../domain/models/bot.dart';
import '../../../../shared/rich_text/rich_post_content.dart';
import '../../data/space_notes.dart';

/// The agent team's memory: the shared AGENTS.md every agent reads, and
/// each agent's own notes. Written as Markdown, read back rendered.
class SpaceMemoryTab extends ConsumerStatefulWidget {
  const SpaceMemoryTab({super.key, required this.spaceId, this.agents = const []});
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

  AsyncNotifierProvider<SpaceNotes, String> get _notes => spaceNotesProvider((space: widget.spaceId, agent: _agent));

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
      if (mounted) context.showMessage(context.l10n.saveFailed(errorText(e)));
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
      final leave = await askFirst(
        context,
        title: context.l10n.discardYourChanges,
        text: context.l10n.theseNotesHaveChangesThatAre,
        action: context.l10n.discard,
        cancel: context.l10n.keepEditing,
        danger: true,
      );
      if (!leave || !mounted) return;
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
            ChoiceChips(
              labels: [context.l10n.shared, for (final a in widget.agents) a.name],
              selected: 1 + widget.agents.indexWhere((a) => a.id == _agent),
              onSelected: (i) => _choose(i == 0 ? '' : widget.agents[i - 1].id),
            ),
          ],
          SizedBox(height: context.space(10)),
          Expanded(
            child: Container(
              decoration: ShapeDecoration(
                color: ThemeChrome.cardFillColor(context),
                shape: context.style.shapeOf(
                  ThemeChrome.cardCorners(context),
                  side: BorderSide(
                    color: _dirty ? scheme.primary.withValues(alpha: .55) : scheme.outlineVariant.withValues(alpha: .5),
                  ),
                ),
              ),
              clipBehavior: Clip.antiAlias,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: context.insetsDirectional(const EdgeInsetsDirectional.fromSTEB(12, 6, 4, 6)),
                    child: Row(
                      children: [
                        Icon(AppIcons.fileText, size: context.iconSize(15), color: scheme.onSurfaceVariant),
                        SizedBox(width: context.space(6)),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'AGENTS.md',
                                style: TextStyle(fontSize: context.text.small, fontWeight: context.weight(700)),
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
                                  color: _dirty ? scheme.primary : scheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: _preview ? context.l10n.edit : context.l10n.preview,
                          iconSize: context.iconSize(20),
                          isSelected: _preview,
                          onPressed: loading ? null : () => setState(() => _preview = !_preview),
                          icon: const Icon(AppIcons.eye),
                          selectedIcon: const Icon(AppIcons.pencil),
                        ),
                      ],
                    ),
                  ),
                  const RowLine(inset: 0),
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
                                    style: TextStyle(fontSize: context.text.small, color: scheme.onSurfaceVariant),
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
                            style: TextStyle(fontFamily: 'monospace', fontSize: context.text.small, height: 1.5),
                            decoration: InputDecoration(
                              border: InputBorder.none,
                              enabledBorder: InputBorder.none,
                              focusedBorder: InputBorder.none,
                              filled: false,
                              contentPadding: context.insets(const EdgeInsets.all(12)),
                              hintText: appL10n.data('# Project memory\n\nDecisions, preferences and ways of working…'),
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
          if (_dirty || _saving)
            Padding(
              padding: context.insets(const EdgeInsets.only(top: 12)),
              child: Row(
                spacing: context.space(8),
                children: [
                  Expanded(
                    child: WideButton(label: context.l10n.discard, quiet: true, onPressed: _saving ? null : _discard),
                  ),
                  Expanded(
                    child: WideButton(
                      label: _saving ? context.l10n.saving : context.l10n.save,
                      onPressed: _saving ? null : _save,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
