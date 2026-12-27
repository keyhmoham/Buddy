import 'dart:async';
import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';

/// Takes the emailed code: stays open on a wrong code (the reason shown under
/// the field) and can ask for a new one after a short wait.
class VerifyCodeDialog extends StatefulWidget {
  const VerifyCodeDialog({super.key, 
    required this.email,
    required this.initialDelivery,
    required this.resend,
    required this.verify,
  });

  final String email;
  final String initialDelivery;
  final Future<String> Function() resend;
  final Future<void> Function(String code) verify;

  @override
  State<VerifyCodeDialog> createState() => _VerifyCodeDialogState();
}

class _VerifyCodeDialogState extends State<VerifyCodeDialog> {
  static const _cooldown = 60;
  final _code = TextEditingController();
  late String _delivery = widget.initialDelivery;
  Timer? _timer;
  int _wait = _cooldown;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _startWait();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _code.dispose();
    super.dispose();
  }

  void _startWait() {
    _timer?.cancel();
    _wait = _cooldown;
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted) return t.cancel();
      setState(() => _wait--);
      if (_wait <= 0) t.cancel();
    });
  }

  /// The code as typed or pasted: no spaces ("123 456").
  static String clean(String raw) => raw.replaceAll(RegExp(r'\s+'), '');

  Future<void> _submit() async {
    final code = clean(_code.text);
    if (code.isEmpty || _busy) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.verify(code);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        setState(() {
          _busy = false;
          _error = context.l10n.verificationFailed(error);
        });
      }
    }
  }

  Future<void> _resend() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final delivery = await widget.resend();
      if (!mounted) return;
      setState(() => _delivery = delivery);
      _startWait();
    } catch (error) {
      if (mounted) _error = context.l10n.verificationFailed(error);
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) {
    final fa = Localizations.localeOf(context).languageCode == 'fa';
    return AlertDialog(
      title: Text(context.l10n.verifyEmail),
      content: TextField(
        controller: _code,
        autofocus: true,
        keyboardType: TextInputType.number,
        autofillHints: const [AutofillHints.oneTimeCode],
        onSubmitted: (_) => _submit(),
        decoration: InputDecoration(
          labelText: _delivery == 'log'
              ? context.l10n.n6DigitCodeAskTheNode
              : context.l10n.n6DigitCodeSentTo(widget.email),
          errorText: _error,
          errorMaxLines: 4,
        ),
      ),
      actions: [
        TextButton(
          onPressed: _busy || _wait > 0 ? null : _resend,
          child: Text(
            _wait > 0
                ? (fa ? 'ارسال دوباره (${_wait}s)' : 'Resend (${_wait}s)')
                : (fa ? 'ارسال دوباره' : 'Resend'),
          ),
        ),
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: Text(context.l10n.cancel),
        ),
        FilledButton(
          onPressed: _busy ? null : _submit,
          child: Text(context.l10n.continueLabel2),
        ),
      ],
    );
  }
}
