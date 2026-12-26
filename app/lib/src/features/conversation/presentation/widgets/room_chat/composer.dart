part of '../room_chat.dart';

String _quoteText(RoomMessage m) {
  // Strip AG-UI fences so reply quotes don't leak raw ```agui JSON.
  final parsed = parseAgUiBody(parseReplies(m.body).text);
  var body = parsed.caption.replaceAll(RegExp(r'\s+'), ' ').trim();
  if (body.isEmpty && parsed.surface != null) {
    final title = parsed.surface!.title.trim();
    body = title.isNotEmpty ? title : appL10n.interactiveUi;
  }
  if (body.isNotEmpty) return body;
  return m.attachments.isEmpty ? appL10n.message2 : appL10n.attachment2;
}

/// Default single-line message composer height (Material control size).
const double _composerHeight = 56;

/// Shared size for attach / mention / dictate / send in the composer row.
const double _composerIconSize = 40;

/// Uniform gap between composer icon buttons (and the field).
const double _composerIconGap = 4;

/// Composer.
mixin _RoomChatComposer on _RoomChatBase {
  // The banner above the composer while replying to or changing a message.
  Widget _composerBanner() {
    final scheme = Theme.of(context).colorScheme;
    final editing = _editing;
    final target = editing ?? _replyTo!;
    final who = _isMine(target) ? 'yourself' : _senderOf(target).name;
    return Container(
      margin: const EdgeInsets.fromLTRB(4, 2, 4, 6),
      padding: const EdgeInsetsDirectional.fromSTEB(10, 6, 4, 6),
      decoration: BoxDecoration(
        color: context.surfaceColor(SurfaceRole.inset),
        borderRadius: BorderRadius.circular(AppShape.innerOf(context)),
        border: BorderDirectional(start: BorderSide(color: scheme.primary, width: 3)),
      ),
      child: Row(
        children: [
          Icon(
            editing != null ? AppIcons.pencil : AppIcons.reply,
            size: 18,
            color: scheme.primary,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  editing != null ? context.l10n.editMessage : context.l10n.replyTo(who),
                  style: TextStyle(
                    fontSize: AppText.small,
                    fontWeight: FontWeight.w700,
                    color: scheme.primary,
                  ),
                ),
                Text(
                  _quoteText(target),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: AppText.small,
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          IconButton(
            tooltip: editing != null ? context.l10n.cancelEdit : context.l10n.cancelReply,
            visualDensity: VisualDensity.compact,
            onPressed: () => setState(() {
              if (_editing != null) input.clear();
              _editing = null;
              _replyTo = null;
            }),
            icon: const Icon(AppIcons.close, size: 18),
          ),
        ],
      ),
    );
  }

  ButtonStyle _composerIconStyle({
    Color? backgroundColor,
    Color? foregroundColor,
  }) => IconButton.styleFrom(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
    minimumSize: const Size(_composerIconSize, _composerIconSize),
    maximumSize: const Size(_composerIconSize, _composerIconSize),
    tapTargetSize: MaterialTapTargetSize.shrinkWrap,
    padding: EdgeInsets.zero,
    visualDensity: VisualDensity.compact,
  );

  ButtonStyle _composerSendStyle({
    Color? backgroundColor,
    Color? foregroundColor,
  }) => _composerIconStyle(
    backgroundColor: backgroundColor,
    foregroundColor: foregroundColor,
  );

  Widget _composer() {
    final scheme = Theme.of(context).colorScheme;
    final shell = ThemeChrome.inputShell(context, elevated: widget.flat);
    final notice = widget.composerNotice;
    if (notice != null) {
      if (widget.composerBar case final Widget bar) return bar;
      return Container(
        constraints: const BoxConstraints(minHeight: _composerHeight),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: context.flatDesign ? context.palette.card : shell.color,
          borderRadius: context.flatDesign
              ? BorderRadius.circular(AppShape.card)
              : shell.radius,
        ),
        child: Row(
          children: [
            Icon(AppIcons.blocked, size: 18, color: scheme.onSurfaceVariant),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                notice,
                style: TextStyle(fontSize: AppText.label, color: scheme.onSurfaceVariant),
              ),
            ),
          ],
        ),
      );
    }
    final work = _work;
    final hasChrome =
        _drafts.isNotEmpty ||
        _mentions.isNotEmpty ||
        _editing != null ||
        _replyTo != null ||
        (widget.keyboardPanel != null && _kbOpen) ||
        (_editing == null &&
            _voicePhase == null &&
            PromptCommandSuggestions.matches(input.text)) ||
        _voicePhase != null;
    final inputRow = _composerInputRow(scheme);
    final flat = context.flatDesign;
    Widget shelled(Widget child) => flat
        ? ChatIsland(solid: true, child: child)
        : Material(
            color: shell.color,
            elevation: shell.elevation,
            shadowColor: Colors.black.withValues(alpha: .25),
            borderRadius: shell.radius,
            clipBehavior: Clip.antiAlias,
            child: child,
          );
    final box = shelled(
      Padding(
        padding: EdgeInsets.symmetric(
          horizontal: flat ? 8 : math.max(6.0, shell.padding.left * 0.75),
          vertical: hasChrome ? 6 : 0,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_drafts.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(4, 2, 4, 6),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final d in _drafts) _draftChip(d)],
                  ),
                ),
              ),
            if (_mentions.isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 2, 6, 4),
                child: Align(
                  alignment: AlignmentDirectional.centerStart,
                  child: Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      for (final id in _mentions)
                        InputChip(
                          visualDensity: VisualDensity.compact,
                          shape: const StadiumBorder(),
                          avatar: const Icon(
                            AppIcons.bot,
                            size: 16,
                          ),
                          label: Text(
                            '@${_mentionNames[id] ?? id}',
                            style: const TextStyle(fontSize: AppText.small),
                          ),
                          onDeleted: () => _removeMention(id),
                        ),
                    ],
                  ),
                ),
              ),
            if (_editing != null || _replyTo != null) _composerBanner(),
            if (_editing == null &&
                _voicePhase == null &&
                PromptCommandSuggestions.matches(input.text))
              PromptCommandSuggestions(
                typed: input.text,
                onPick: _pickCommand,
                extra: widget.botCommands,
                showDefaults: widget.botCommands.isEmpty,
              ),
            if (_voicePhase != null)
              VoiceRecorderBar(
                phase: _voicePhase!,
                startedAt: _voiceStartedAt,
                level: () => _voiceRecorder?.level ?? 0,
                file: _voiceFile,
                onStop: () => unawaited(_stopVoiceForPreview()),
                onCancel: () => unawaited(_cancelVoiceMessage()),
                onSend: () => unawaited(_sendVoiceMessage()),
                onLimit: () => unawaited(_stopVoiceForPreview()),
              )
            else
              ConstrainedBox(
                constraints: const BoxConstraints(minHeight: _composerHeight),
                child: inputRow,
              ),
            if (widget.keyboardPanel != null && _kbOpen && _voicePhase == null)
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: math.min(300, MediaQuery.sizeOf(context).height * .38)),
                child: SingleChildScrollView(
                  key: const ValueKey('bot-keyboard'),
                  padding: const EdgeInsets.fromLTRB(2, 4, 2, 6),
                  child: widget.keyboardPanel!,
                ),
              ),
          ],
        ),
      ),
    );
    final deps = widget.dependencies;
    final banner = widget.suggestions && deps != null
        ? Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SuggestionBanner(
              dependencies: deps,
              onOpenTasks: () => showTasksPanel(context, deps),
            ),
          )
        : null;
    if (work == null && banner == null) return box;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (banner != null) banner,
        if (work != null)
          RoomWorkNeeds(work: work, onAnswer: _answer, onRunAgain: _runAgain),
        box,
      ],
    );
  }

  /// One-row bar: attach / mention, the text field, mic and send.
  Widget _composerInputRow(ColorScheme scheme) {
    final api = _actions;
    final muted = context.palette.muted;
    final canAttach =
        !_sending &&
        (api == null ||
            api.canAttach ||
            api.canPickFolder ||
            api.canDesign ||
            widget.mentionable.isNotEmpty ||
            widget.attachExtras.isNotEmpty);
    final attach = _composerAction(
      AppIcons.plus,
      context.l10n.attachFile,
      canAttach ? (ctx) => _showAttachSheet(ctx) : null,
    );
    final field = TextField(
      controller: input,
      enabled: !_sending,
      focusNode: _inputFocus,
      onSubmitted: _submit,
      onChanged: _typed,
      minLines: 1,
      maxLines: 5,
      textInputAction: TextInputAction.send,
      style: const TextStyle(fontSize: AppText.body),
      decoration: InputDecoration(
        hintText: (_work?.questions.isNotEmpty ?? false)
            ? context.l10n.answer2(_work!.questions.first.agent)
            : widget.hint.isEmpty
            ? inlineText(
                context,
                'Message ${widget.room}',
                'پیام به ${widget.room}',
              )
            : context.l10n.data(widget.hint),
        hintMaxLines: 1,
        filled: false,
        isDense: true,
        contentPadding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
        hintStyle: TextStyle(
          fontSize: AppText.body,
          fontWeight: FontWeight.w400,
          color: muted,
        ),
        border: InputBorder.none,
        enabledBorder: InputBorder.none,
        focusedBorder: InputBorder.none,
        disabledBorder: InputBorder.none,
      ),
    );
    // While agents work, an empty composer's button stops them.
    final stop =
        _busy &&
        !_sending &&
        _editing == null &&
        input.text.trim().isEmpty &&
        _drafts.isEmpty;
    // The mic records a voice message while nothing is written, and takes down
    // what is said into a message that has begun.
    final recordVoice = !stop && _canRecordVoice;
    Widget send;
    if (stop) {
      send = IconButton.filled(
        tooltip: context.l10n.stopTheWorkInProgress,
        style: _composerSendStyle(
          backgroundColor: scheme.error,
          foregroundColor: scheme.onError,
        ),
        onPressed: (_work?.stopping ?? false) ? null : _stopWork,
        icon: Icon(AppIcons.squareFilled, size: 18, color: scheme.onError),
      );
    } else {
      send = IconButton.filled(
        tooltip: widget.sendMenu.isNotEmpty && _editing == null ? null : context.l10n.send,
        style: _composerSendStyle(),
        onPressed: _sending ? null : () => _submit(input.text),
        icon: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            : const Icon(AppIcons.send, size: 20),
      );
      if (widget.sendMenu.isNotEmpty && _editing == null) {
        // The button's own tooltip would take the long press: the tooltip is kept, but only shown by hovering.
        send = GestureDetector(
          key: const ValueKey('send-options'),
          onLongPress: _sending || (input.text.trim().isEmpty && _drafts.isEmpty) ? null : _sendOptions,
          onSecondaryTap: _sending || (input.text.trim().isEmpty && _drafts.isEmpty) ? null : _sendOptions,
          child: Tooltip(message: context.l10n.send, triggerMode: TooltipTriggerMode.manual, child: ExcludeSemantics(child: send)),
        );
      }
    }
    final deps = widget.dependencies;
    final mic = recordVoice
        ? IconButton(
            tooltip: context.l10n.recordAVoiceMessage,
            style: _composerIconStyle(foregroundColor: muted),
            onPressed: _sending ? null : () => unawaited(_startVoiceMessage()),
            icon: const Icon(AppIcons.mic, size: 22),
          )
        : deps == null || _sending || _editing != null
        ? null
        : DictationButton(
            dependencies: deps,
            onText: _dictated,
            style: _composerIconStyle(foregroundColor: muted),
          );
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      spacing: _composerIconGap,
      children: [
        attach,
        Expanded(child: field),
        if (widget.keyboardPanel != null && _voicePhase == null)
          IconButton(
            key: const ValueKey('bot-keyboard-toggle'),
            tooltip: _kbOpen ? context.l10n.botKeyboardHide : context.l10n.botKeyboardShow,
            style: _composerIconStyle(foregroundColor: muted),
            onPressed: _toggleBotKeyboard,
            icon: Icon(_kbOpen ? AppIcons.keyboard : AppIcons.layoutGrid, size: 22),
          ),
        ?mic,
        send,
      ],
    );
  }

  Widget _composerAction(
    IconData icon,
    String tooltip,
    void Function(BuildContext)? onTap,
  ) => Builder(
    builder: (ctx) => IconButton(
      tooltip: tooltip,
      style: _composerIconStyle(foregroundColor: ctx.palette.muted),
      onPressed: onTap == null ? null : () => onTap(ctx),
      icon: Icon(icon, size: 22),
    ),
  );
}
