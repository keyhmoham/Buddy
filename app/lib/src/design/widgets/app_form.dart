import 'package:flutter/material.dart';

import '../../core/l10n/l10n.dart';
import '../../design/widgets/overlay_panels.dart';
import '../customization/app_style.dart';
import '../theme/style_context.dart';
import 'app_inputs.dart';
import 'app_text_field.dart';
import 'page_parts.dart';
import 'scroll_edges.dart';

/// Shows [form] as a bottom sheet on phones and as a glass dialog elsewhere, and
/// returns what the form pops with.
Future<T?> showAppForm<T>(BuildContext context, Widget form, {double maxWidth = 580}) =>
    showAdaptivePanel<T>(context, form, maxWidth: maxWidth, maxHeight: 780, heightFactor: null);

/// The frame every form, question and note of the app shares: its name, what
/// scrolls, and the buttons that stay at the bottom.
class AppFormFrame extends StatelessWidget {
  const AppFormFrame({
    super.key,
    required this.title,
    required this.children,
    required this.submit,
    required this.onSubmit,
    this.subtitle,
    this.destructive = false,
    this.busy = false,
    this.error = '',
    this.cancel,
    this.cancels = true,
    this.formKey,
    this.submitKey,
  });
  final String title;
  final String? subtitle;
  final List<Widget> children;
  final String submit;
  final VoidCallback? onSubmit;
  final bool destructive;

  /// It is on its way: the button turns, and nothing else can be pressed.
  final bool busy;

  /// Why it did not work, above the buttons, where the eye is.
  final String error;

  /// What the way out is called; "Cancel" when null.
  final String? cancel;

  /// Off for something that is only read: one button is enough.
  final bool cancels;
  final GlobalKey<FormState>? formKey;

  /// Of the main button, for tests.
  final Key? submitKey;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final compact = MediaQuery.sizeOf(context).width < 600;
    return Form(
      key: formKey,
      child: ScrollEdges(
        hug: true,
        bottom: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (error.isNotEmpty) FormProblem(error),
            Padding(
              padding: context.insets(const EdgeInsets.fromLTRB(16, 0, 16, 16)),
              child: Row(
                children: [
                  if (cancels) ...[
                    TextButton(
                      style: TextButton.styleFrom(
                        minimumSize: const Size(72, 48),
                        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: context.text.body),
                      ),
                      onPressed: busy ? null : () => Navigator.pop(context),
                      child: Text(cancel ?? context.l10n.cancel),
                    ),
                    SizedBox(width: context.space(8)),
                  ],
                  Expanded(
                    child: FilledButton(
                      key: submitKey,
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(48),
                        textStyle: Theme.of(context).textTheme.labelLarge?.copyWith(fontSize: context.text.body),
                        backgroundColor: destructive ? scheme.error : null,
                        foregroundColor: destructive ? scheme.onError : null,
                      ),
                      onPressed: busy ? null : onSubmit,
                      child: busy
                          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                          : Text(submit, maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: context.insets(EdgeInsets.fromLTRB(16, compact ? 0 : 16, 16, 8)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SheetTitle(title, text: subtitle ?? ''),
              for (var i = 0; i < children.length; i++) ...[
                if (i > 0) SizedBox(height: context.space(16)),
                children[i],
              ],
            ],
          ),
        ),
      ),
    );
  }
}

/// Why something in a form or a sheet did not work.
class FormProblem extends StatelessWidget {
  const FormProblem(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: context.insets(const EdgeInsets.fromLTRB(20, 8, 20, 0)),
    child: Semantics(
      liveRegion: true,
      child: Text(
        text,
        maxLines: 5,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(fontSize: context.text.label, height: 1.45, color: context.palette.danger),
      ),
    ),
  );
}

/// Asks before an action; true when the person goes on. [forGood] adds a tick
/// for what cannot be undone.
Future<bool> askFirst(
  BuildContext context, {
  required String title,
  required String action,
  String text = '',
  String? cancel,
  bool danger = false,
  bool forGood = false,
}) async =>
    await showAppForm<bool>(
      context,
      _Question(title: title, text: text, action: action, cancel: cancel, danger: danger || forGood, forGood: forGood),
      maxWidth: 440,
    ) ==
    true;

class _Question extends StatefulWidget {
  const _Question({
    required this.title,
    required this.text,
    required this.action,
    required this.cancel,
    required this.danger,
    required this.forGood,
  });
  final String title, text, action;
  final String? cancel;
  final bool danger, forGood;
  @override
  State<_Question> createState() => _QuestionState();
}

class _QuestionState extends State<_Question> {
  bool understood = false;
  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: widget.title,
    subtitle: widget.text,
    destructive: widget.danger,
    cancel: widget.cancel,
    submit: widget.action,
    onSubmit: widget.forGood && !understood ? null : () => Navigator.pop(context, true),
    children: [
      if (widget.forGood)
        AppConfirmCheck(
          value: understood,
          onChanged: (v) => setState(() => understood = v),
          label: context.l10n.iUnderstandThisCannotBeUndone,
        ),
    ],
  );
}

/// One text an [askTexts] form asks for.
class AskField {
  const AskField(
    this.label, {
    this.key,
    this.hint = '',
    this.help = '',
    this.initial = '',
    this.lines = 1,
    this.maxLength,
    this.obscure = false,
    this.code = false,
    this.optional = false,
    this.keyboard,
    this.capitals = TextCapitalization.none,
    this.autofill,
    this.check,
  });

  /// Above the field; may be empty when the question itself names it.
  final String label;

  /// Of the field, for tests.
  final Key? key;
  final String hint, help, initial;
  final int lines;
  final int? maxLength;
  final bool obscure, code;

  /// May stay empty.
  final bool optional;
  final TextInputType? keyboard;
  final TextCapitalization capitals;
  final Iterable<String>? autofill;

  /// What is wrong with a text, or null.
  final String? Function(String text)? check;
}

/// Asks for a few texts at once; null when it was called off. They come back in
/// the order of [fields], with no space around them. [above] them can stand
/// what is needed to answer.
Future<List<String>?> askTexts(
  BuildContext context, {
  required String title,
  required List<AskField> fields,
  String text = '',
  String? action,
  List<Widget> above = const [],
}) => showAppForm<List<String>>(
  context,
  _TextQuestion(title: title, text: text, action: action, fields: fields, above: above),
  maxWidth: 460,
);

/// Asks for one text; null when it was called off. What comes back has no space
/// around it, and is empty only with [optional].
Future<String?> askText(
  BuildContext context, {
  required String title,
  String text = '',
  String label = '',
  String hint = '',
  String help = '',
  String initial = '',
  String? action,
  int lines = 1,
  int? maxLength,
  bool obscure = false,
  bool code = false,
  bool optional = false,
  TextInputType? keyboard,
  String? Function(String text)? check,
}) async => (await askTexts(
  context,
  title: title,
  text: text,
  action: action,
  fields: [
    AskField(
      label,
      hint: hint,
      help: help,
      initial: initial,
      lines: lines,
      maxLength: maxLength,
      obscure: obscure,
      code: code,
      optional: optional,
      keyboard: keyboard,
      check: check,
    ),
  ],
))?.first;

class _TextQuestion extends StatefulWidget {
  const _TextQuestion({
    required this.title,
    required this.text,
    required this.action,
    required this.fields,
    required this.above,
  });
  final String title, text;
  final String? action;
  final List<AskField> fields;
  final List<Widget> above;

  @override
  State<_TextQuestion> createState() => _TextQuestionState();
}

class _TextQuestionState extends State<_TextQuestion> {
  late final _typed = [for (final f in widget.fields) TextEditingController(text: f.initial)];
  late final _wrong = List<String?>.filled(widget.fields.length, null);

  @override
  void initState() {
    super.initState();
    // The first is ready to be typed over, a file's name without its ending.
    final name = _typed.first.text, dot = name.lastIndexOf(RegExp(r'\.\w{1,5}$'));
    _typed.first.selection = TextSelection(baseOffset: 0, extentOffset: dot > 0 ? dot : name.length);
  }

  @override
  void dispose() {
    for (final c in _typed) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _complete => widget.fields.indexed.every((f) => f.$2.optional || _typed[f.$1].text.trim().isNotEmpty);

  void _done() {
    if (!_complete) return;
    final texts = [for (final c in _typed) c.text.trim()];
    setState(() {
      for (final (i, f) in widget.fields.indexed) {
        _wrong[i] = f.check?.call(texts[i]);
      }
    });
    if (_wrong.every((w) => w == null)) Navigator.pop(context, texts);
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge(_typed),
    builder: (context, _) => AppFormFrame(
      title: widget.title,
      subtitle: widget.text,
      submit: widget.action ?? context.l10n.save,
      onSubmit: _complete ? _done : null,
      children: [
        ...widget.above,
        for (final (i, f) in widget.fields.indexed)
          AppTextField(
            key: f.key,
            controller: _typed[i],
            label: f.label,
            hint: f.hint,
            help: f.help,
            error: _wrong[i],
            lines: f.lines,
            maxLength: f.maxLength,
            obscure: f.obscure,
            code: f.code,
            keyboard: f.keyboard,
            capitals: f.capitals,
            autofill: f.autofill,
            autofocus: i == 0,
            action: f.lines > 1
                ? null
                : i < widget.fields.length - 1
                ? TextInputAction.next
                : TextInputAction.done,
            onChanged: (_) {
              if (_wrong[i] != null) setState(() => _wrong[i] = null);
            },
            onSubmitted: f.lines > 1 || i < widget.fields.length - 1 ? null : (_) => _done(),
          ),
      ],
    ),
  );
}

/// Something to read, with one button that closes it.
Future<void> showNote(
  BuildContext context, {
  required String title,
  String text = '',
  List<Widget> children = const [],
  double maxWidth = 520,
}) => showAppForm<void>(
  context,
  Builder(
    builder: (context) => AppFormFrame(
      title: title,
      subtitle: text,
      cancels: false,
      submit: context.l10n.done,
      onSubmit: () => Navigator.pop(context),
      children: children,
    ),
  ),
  maxWidth: maxWidth,
);
