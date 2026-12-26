part of '../room_chat.dart';

/// Voice message.
mixin _RoomChatVoiceMessage on _RoomChatBase {
  /// Empty composer → record a voice note (Decillion: send button is a mic).
  @override
  bool get _canRecordVoice {
    final api = _actions;
    if (api == null || widget.composerNotice != null) {
      return false;
    }
    // Saved notes use live voice / dictation, not chat voice notes.
    if (widget.saved) return false;
    if (_sending || _editing != null || _voicePhase != null) return false;
    if (input.text.trim().isNotEmpty || _drafts.isNotEmpty) return false;
    // Person DMs / notes, project rooms, or a connected network's chat that takes voice.
    return api.canRecordVoice;
  }

  @override
  Future<void> _startVoiceMessage() async {
    if (!_canRecordVoice) return;
    final recorder = VoiceMessageRecorder();
    try {
      await recorder.start();
    } catch (e) {
      await recorder.dispose();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('$e')));
      return;
    }
    if (!mounted) {
      await recorder.dispose();
      return;
    }
    setState(() {
      _voiceRecorder = recorder;
      _voicePhase = 'recording';
      _voiceFile = null;
      _voiceStartedAt = recorder.startedAt;
    });
  }

  @override
  Future<void> _stopVoiceForPreview() async {
    final recorder = _voiceRecorder;
    if (recorder == null || _voicePhase != 'recording') return;
    try {
      final file = await recorder.stop();
      if (!mounted) return;
      if (!voiceLongEnough(file.durationMs)) {
        await _cancelVoiceMessage();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              context.l10n.thatWasTooShortTapThe,
            ),
          ),
        );
        return;
      }
      setState(() {
        _voicePhase = 'stopped';
        _voiceFile = file;
      });
    } catch (e) {
      await _cancelVoiceMessage();
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.recordFailed(e))));
    }
  }

  @override
  Future<void> _cancelVoiceMessage() async {
    final recorder = _voiceRecorder;
    _voiceRecorder = null;
    _voicePhase = null;
    _voiceFile = null;
    if (recorder != null) {
      try {
        await recorder.cancel();
      } catch (_) {}
      try {
        await recorder.dispose();
      } catch (_) {}
    }
    if (mounted) setState(() {});
  }

  @override
  Future<void> _sendVoiceMessage() async {
    final deps = widget.dependencies;
    if (deps == null || _sending) return;
    var file = _voiceFile;
    final recorder = _voiceRecorder;
    if (file == null && recorder != null && _voicePhase == 'recording') {
      try {
        file = await recorder.stop();
      } catch (e) {
        if (!mounted) return;
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(context.l10n.recordFailed(e))));
        return;
      }
    }
    if (file == null) return;
    if (!voiceLongEnough(file.durationMs)) {
      await _cancelVoiceMessage();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            context.l10n.thatWasTooShortTapThe,
          ),
        ),
      );
      return;
    }
    setState(() {
      _sending = true;
      _voicePhase = null;
      _voiceFile = null;
      _voiceRecorder = null;
    });
    try {
      await recorder?.dispose();
    } catch (_) {}
    try {
      final draft = DraftAttachment(
        name: file.name,
        mime: file.mime,
        bytes: file.bytes,
        // Only a store that keeps voice notes as such takes the length and waveform.
        voice: _actions?.storesVoice ?? false,
        durationMs: file.durationMs,
        waveform: file.waveform,
      );
      await _uploadDraft(draft);
      if (!draft.uploaded || draft.fileId.isEmpty) {
        throw StateError(draft.error ?? appL10n.uploadFailed);
      }
      await widget.onSend?.call('', const [], [
        draft.fileId,
      ], replyTo: _replyTo?.id ?? '');
      if (!mounted) return;
      setState(() => _replyTo = null);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.l10n.voiceSendFailed(e))));
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }
}
