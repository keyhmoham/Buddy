import 'dart:async';

import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/error_text.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_text_field.dart';
import '../../../design/widgets/page_metrics.dart';
import '../../../design/widgets/page_parts.dart';

/// Takes the emailed code: stays open on a wrong code (the reason shown under
/// the field) and can ask for a new one after a short wait.
class VerifyCodeForm extends StatefulWidget {
  const VerifyCodeForm({
    super.key,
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
  State<VerifyCodeForm> createState() => _VerifyCodeFormState();
}

class _VerifyCodeFormState extends State<VerifyCodeForm> {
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
          _error = context.l10n.verificationFailed(errorText(error));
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
      if (mounted) _error = context.l10n.verificationFailed(errorText(error));
    }
    if (mounted) setState(() => _busy = false);
  }

  @override
  Widget build(BuildContext context) => AppFormFrame(
    title: context.l10n.verifyEmail,
    subtitle: _delivery == 'log' ? context.l10n.n6DigitCodeAskTheNode : context.l10n.n6DigitCodeSentTo(widget.email),
    submit: context.l10n.continueLabel2,
    busy: _busy,
    onSubmit: _submit,
    children: [
      AppTextField(
        controller: _code,
        label: context.l10n.code,
        error: _error,
        autofocus: true,
        keyboard: TextInputType.number,
        autofill: const [AutofillHints.oneTimeCode],
        onSubmitted: (_) => _submit(),
      ),
      WideButton(
        quiet: true,
        label: _wait > 0 ? context.l10n.sendAgainIn(localDigits(context, '$_wait')) : context.l10n.sendItAgain,
        onPressed: _busy || _wait > 0 ? null : _resend,
      ),
    ],
  );
}
