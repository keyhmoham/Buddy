import 'dart:async';

import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/theme/style_context.dart';
import '../../design/tokens/app_icons.dart';
import '../../design/tokens/theme_surface.dart';
import 'card_frame.dart';

/// Calls a node action for a card (a secret, a task).
typedef AgUiInvoke =
    Future<dynamic> Function(
      String namespace,
      String action,
      Map<String, dynamic> body,
    );

/// What governance cards need from the conversation around them: a way to
/// call the node and the project the message belongs to. Rooms provide it;
/// without one the cards show their content and say where to answer.
class AgUiActions extends InheritedWidget {
  const AgUiActions({
    super.key,
    required this.invoke,
    this.spaceId = '',
    this.roomId = '',
    this.onOpenComputer,
    this.onOpenTasks,
    this.connectBuilder,
    required super.child,
  });

  final AgUiInvoke invoke;
  final String spaceId;
  final String roomId;

  /// Opens the project computer (after taking control).
  final VoidCallback? onOpenComputer;

  /// Opens the person's tasks.
  final VoidCallback? onOpenTasks;

  /// Draws a login card (an app asks the person to sign in): the rooms give
  /// it the node, since signing in is the tools feature's to run.
  final Widget Function(BuildContext context, Map<String, dynamic> props)?
  connectBuilder;

  static AgUiActions? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AgUiActions>();

  @override
  bool updateShouldNotify(AgUiActions old) =>
      old.invoke != invoke || old.spaceId != spaceId || old.roomId != roomId;
}

Map<String, dynamic> _map(dynamic v) =>
    v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};

String _error(Object e) {
  final text = '$e';
  final i = text.indexOf(':');
  return i > 0 && i < 40 ? text.substring(i + 1).trim() : text;
}

Widget _note(BuildContext context, String text, {bool error = false}) =>
    AgUiNote(text, error: error);

/// A masked box for a credential an agent needs. The value goes to the
/// node's vault and never into the conversation; the agent uses it by name.
class AgUiSecret extends StatefulWidget {
  const AgUiSecret({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  State<AgUiSecret> createState() => _AgUiSecretState();
}

class _AgUiSecretState extends State<AgUiSecret> {
  final value = TextEditingController();
  bool hidden = true;
  bool busy = false;
  String done = '';
  String error = '';

  @override
  void dispose() {
    value.dispose();
    super.dispose();
  }

  Future<void> _send({bool decline = false}) async {
    final actions = AgUiActions.of(context);
    if (actions == null) return;
    if (!decline && value.text.isEmpty) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final request = '${widget.props['request'] ?? widget.props['id'] ?? ''}';
      await actions.invoke(
        'governance',
        decline ? 'secret_decline' : 'secret_submit',
        {'request': request, if (!decline) 'value': value.text},
      );
      value.clear();
      if (mounted) {
        setState(() => done = decline ? appL10n.data('Declined') : appL10n.data('Saved to the vault'));
      }
    } catch (e) {
      if (mounted) setState(() => error = _error(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    final site = '${p['site'] ?? ''}';
    return AgUiCard(
      icon: AppIcons.keyRound,
      title: context.l10n.anAgentNeedsThing('${p['name'] ?? context.l10n.aCredential}'),
      subtitle: site.isEmpty ? '' : context.l10n.forLabel(site),
      status: done,
      statusTone: done == appL10n.data('Declined') ? AgUiTone.neutral : AgUiTone.success,
      children: [
        if ('${p['reason'] ?? ''}'.isNotEmpty)
          Text(
            '${p['reason']}',
            style: TextStyle(fontSize: context.text.label, height: 1.35),
          ),
        if (done.isNotEmpty)
          const SizedBox.shrink()
        else if (AgUiActions.of(context) == null)
          _note(context, context.l10n.openThisConversationInTheApp)
        else ...[
          TextField(
            controller: value,
            obscureText: hidden,
            enableSuggestions: false,
            autocorrect: false,
            onSubmitted: (_) => _send(),
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: context.surfaceColor(SurfaceRole.inset),
              border: OutlineInputBorder(
                borderRadius: context.corners(12),
              ),
              labelText: '${p['name'] ?? 'Secret'}',
              suffixIcon: IconButton(
                tooltip: hidden ? context.l10n.showLabel : context.l10n.hideLabel,
                icon: Icon(hidden ? AppIcons.eye : AppIcons.eyeOff),
                onPressed: () => setState(() => hidden = !hidden),
              ),
            ),
          ),
          _note(
            context,
            context.l10n.theAgentNeverSeesItIt,
          ),
          Wrap(
            spacing: context.space(8),
            children: [
              FilledButton(
                onPressed: busy ? null : _send,
                child: Text(context.l10n.save),
              ),
              TextButton(
                onPressed: busy ? null : () => _send(decline: true),
                child: Text(context.l10n.decline),
              ),
            ],
          ),
        ],
        if (error.isNotEmpty) _note(context, error, error: true),
      ],
    );
  }
}

/// An agent asks a person to take over the project computer (a sign-in, a
/// captcha). Taking control pauses the project's agents until it is handed
/// back.
class AgUiHandover extends StatefulWidget {
  const AgUiHandover({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  State<AgUiHandover> createState() => _AgUiHandoverState();
}

class _AgUiHandoverState extends State<AgUiHandover> {
  String status = '';
  bool busy = false;
  String error = '';
  final note = TextEditingController();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (status.isEmpty) _load();
  }

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final a = AgUiActions.of(context);
    if (a == null || a.spaceId.isEmpty) return;
    try {
      final out = _map(
        await a.invoke('governance', 'control_state', {'space': a.spaceId}),
      );
      final h = _map(out['handover']);
      if (!mounted) return;
      setState(
        () => status = h['id'] == widget.props['handover'] || h.isEmpty
            ? '${out['status'] ?? ''}'
            : 'other',
      );
    } catch (_) {}
  }

  Future<void> _run(String action) async {
    final a = AgUiActions.of(context);
    if (a == null) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      final out = _map(
        await a.invoke('governance', action, {
          'space': a.spaceId,
          if (action == 'control_release') 'note': note.text,
        }),
      );
      if (!mounted) return;
      setState(() => status = '${_map(out['handover'])['status'] ?? ''}');
      if (action == 'control_take') a.onOpenComputer?.call();
    } catch (e) {
      if (mounted) setState(() => error = _error(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    final a = AgUiActions.of(context);
    final held = status == 'controlled';
    return AgUiCard(
      icon: AppIcons.hand,
      tone: held ? AgUiTone.success : AgUiTone.info,
      title: context.l10n.yourTurnOnTheProjectComputer,
      status: held
          ? context.l10n.youHaveIt
          : status == 'released'
          ? context.l10n.handedBack
          : '',
      statusTone: held ? AgUiTone.success : AgUiTone.neutral,
      children: [
        if ('${p['reason'] ?? ''}'.isNotEmpty)
          Text(
            '${p['reason']}',
            style: TextStyle(fontSize: context.text.label, height: 1.35),
          ),
        if ('${p['url'] ?? ''}'.isNotEmpty) _note(context, '${p['url']}'),
        if (a == null || a.spaceId.isEmpty)
          _note(context, context.l10n.openThisProjectInTheApp)
        else if (held) ...[
          TextField(
            controller: note,
            decoration: InputDecoration(
              isDense: true,
              filled: true,
              fillColor: context.surfaceColor(SurfaceRole.inset),
              border: OutlineInputBorder(
                borderRadius: context.corners(12),
              ),
              hintText: context.l10n.whatYouDidOptional,
            ),
          ),
          Wrap(
            spacing: context.space(8),
            runSpacing: context.space(6),
            children: [
              FilledButton.icon(
                onPressed: busy ? null : () => _run('control_release'),
                icon: Icon(AppIcons.bot, size: context.iconSize(18)),
                label: Text(context.l10n.handBackToTheAgents),
              ),
              if (a.onOpenComputer != null)
                TextButton(
                  onPressed: a.onOpenComputer,
                  child: Text(context.l10n.openComputer),
                ),
            ],
          ),
        ] else if (status == 'released')
          _note(context, context.l10n.theAgentsContinue)
        else
          Align(
            alignment: AlignmentDirectional.centerStart,
            child: FilledButton.icon(
              onPressed: busy ? null : () => _run('control_take'),
              icon: Icon(AppIcons.mouse, size: context.iconSize(18)),
              label: Text(context.l10n.takeControl),
            ),
          ),
        if (error.isNotEmpty) _note(context, error, error: true),
      ],
    );
  }
}

/// A task an agent suggests: Start hands it to the lead, Hide drops it.
class AgUiSuggestion extends StatefulWidget {
  const AgUiSuggestion({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  State<AgUiSuggestion> createState() => _AgUiSuggestionState();
}

class _AgUiSuggestionState extends State<AgUiSuggestion> {
  String done = '';
  bool busy = false;
  String error = '';

  Future<void> _run(String action) async {
    final a = AgUiActions.of(context);
    if (a == null) return;
    setState(() {
      busy = true;
      error = '';
    });
    try {
      await a.invoke('proactive', action, {
        'id': '${widget.props['task'] ?? widget.props['id'] ?? ''}',
      });
      if (mounted) {
        setState(() => done = action == 'task_start' ? appL10n.data('Started') : appL10n.data('Hidden'));
      }
    } catch (e) {
      if (mounted) setState(() => error = _error(e));
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.props;
    final a = AgUiActions.of(context);
    return AgUiCard(
      icon: AppIcons.lightbulb,
      title: '${p['title'] ?? 'A suggestion'}',
      status: done,
      statusTone: done == appL10n.data('Started') ? AgUiTone.success : AgUiTone.neutral,
      children: [
        if ('${p['detail'] ?? ''}'.isNotEmpty)
          Text(
            '${p['detail']}',
            style: TextStyle(fontSize: context.text.label, height: 1.35),
          ),
        if (done.isNotEmpty)
          (a?.onOpenTasks != null && done == appL10n.data('Started'))
              ? Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: TextButton(
                    onPressed: a!.onOpenTasks,
                    child: Text(context.l10n.seeItInTasks),
                  ),
                )
              : const SizedBox.shrink()
        else if (a != null)
          Wrap(
            spacing: context.space(8),
            children: [
              FilledButton(
                onPressed: busy ? null : () => _run('task_start'),
                child: Text(context.l10n.start),
              ),
              TextButton(
                onPressed: busy ? null : () => _run('task_hide'),
                child: Text(context.l10n.hideLabel),
              ),
            ],
          ),
        if (error.isNotEmpty) _note(context, error, error: true),
      ],
    );
  }
}

/// A login card: an app the person needs asks them to sign in, here in the
/// chat. The card carries no credential; signing in is the tools feature's.
class AgUiConnect extends StatelessWidget {
  const AgUiConnect({super.key, required this.props});
  final Map<String, dynamic> props;

  @override
  Widget build(BuildContext context) {
    final build = AgUiActions.of(context)?.connectBuilder;
    if (build != null) return build(context, props);
    return AgUiCard(
      icon: AppIcons.logIn,
      title: context.l10n.signInToApp('${props['name'] ?? context.l10n.anApp}'),
      children: [
        _note(context, context.l10n.openThisConversationInTheApp2),
      ],
    );
  }
}
