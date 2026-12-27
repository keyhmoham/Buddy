import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/context_extensions.dart';
import '../../../data/services/bale_pay_gateway.dart';
import '../../../design/theme/shapes.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_colors.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/tokens/app_spacing.dart';
import '../../../design/widgets/overlay_panels.dart';
import '../../../design/widgets/panel_header.dart';
import '../../../design/widgets/panel_scaffold.dart';
import '../../../design/widgets/quiet_list.dart';
import '../../../design/widgets/sky_ui.dart';
import '../../../design/widgets/soft_card.dart';
import '../../../domain/models/bale_pay.dart';
import '../../../domain/models/gateway_exception.dart';

/// Opens the Bale checkout. [onCredited] runs once the credits are in the
/// wallet, so the wallet behind it can reload.
Future<void> showBalePayPanel(
  BuildContext context, {
  required BalePayApi api,
  required BalePayInfo info,
  VoidCallback? onCredited,
}) => showFloatingPanel(context, BalePayPanel(api: api, info: info, onCredited: onCredited), maxWidth: 560);

/// Opens [uri] in Bale. Only a web link is ever opened: the address comes from
/// the server, and a wallet screen has no business launching anything else.
Future<bool> launchBaleLink(Uri uri) async {
  if (uri.scheme != 'https') return false;
  try {
    return await launchUrl(uri, mode: LaunchMode.externalApplication);
  } catch (_) {
    return false;
  }
}

/// Buy credits with Bale: choose a pack, send the one-time code to the bot, pay
/// the invoice in Bale, and watch the payment until the credits arrive.
///
/// Nothing here decides a price or a credit: the packs and their prices come
/// from the server, the bot checks the amount again before Bale takes money,
/// and the wallet is only credited by the server.
class BalePayPanel extends StatefulWidget {
  const BalePayPanel({
    super.key,
    required this.api,
    required this.info,
    this.onCredited,
    this.launch = launchBaleLink,
    this.pollEvery = const Duration(seconds: 3),
  });

  final BalePayApi api;
  final BalePayInfo info;
  final VoidCallback? onCredited;

  /// How a link is opened (replaced in tests).
  final Future<bool> Function(Uri uri) launch;
  final Duration pollEvery;

  @override
  State<BalePayPanel> createState() => _BalePayPanelState();
}

class _BalePayPanelState extends State<BalePayPanel> {
  BalePack? _choosing;
  BaleCheckout? _checkout;
  BalePayStatus _status = BalePayStatus.pending;
  String? _error;
  Timer? _timer;
  var _polling = false;
  var _pollFailures = 0;
  var _notified = false;
  var _opened = false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _start(BalePack pack) async {
    if (_choosing != null) return;
    setState(() {
      _choosing = pack;
      _error = null;
    });
    try {
      final c = await widget.api.balePayCheckout(pack.id);
      if (!mounted) return;
      setState(() {
        _checkout = c;
        _status = c.payment.status;
        _choosing = null;
      });
      _timer = Timer.periodic(widget.pollEvery, (_) => _poll());
      await _open();
    } on GatewayException catch (e) {
      if (!mounted) return;
      setState(() {
        _choosing = null;
        _error = switch (e.code) {
          'rate_limited' => context.l10n.tooManyAttemptsWaitAMinute,
          'payments_disabled' => context.l10n.balePaymentsAreTurnedOffOn,
          _ => e.message,
        };
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _choosing = null;
        _error = context.l10n.couldNotStartThePaymentCheck;
      });
    }
  }

  Future<void> _poll() async {
    final c = _checkout;
    if (c == null || _polling || _status.isFinal) return;
    _polling = true;
    try {
      final p = await widget.api.balePayStatus(c.payment.id);
      if (!mounted) return;
      _pollFailures = 0;
      if (p.status != _status || _error != null) {
        setState(() {
          _status = p.status;
          _error = null;
        });
      }
      if (_status.isFinal) {
        _timer?.cancel();
        if (_status == BalePayStatus.credited && !_notified) {
          _notified = true;
          widget.onCredited?.call();
        }
      }
    } on GatewayException catch (e) {
      if (!mounted) return;
      // The payment is gone (or is not this person's): there is nothing to wait for.
      if (e.status == 404) {
        _timer?.cancel();
        setState(() => _error = appL10n.data('This payment could not be found. Start again.'));
      } else {
        _failed();
      }
    } catch (_) {
      if (mounted) _failed();
    } finally {
      _polling = false;
    }
  }

  /// A lost poll is not a lost payment: keep asking, and say so after a few misses.
  void _failed() {
    _pollFailures++;
    if (_pollFailures == 3) {
      setState(
        () => _error = appL10n.data('Cannot reach the server. Still trying; a payment you already made is safe.'),
      );
    }
  }

  Future<void> _open() async {
    final c = _checkout;
    if (c == null) return;
    final uri = Uri.tryParse(c.startUrl.isNotEmpty ? c.startUrl : c.botUrl);
    final ok = uri != null && await widget.launch(uri);
    if (!mounted) return;
    setState(() => _opened = ok);
    if (!ok) {
      context.showMessage(context.l10n.couldNotOpenBaleCopyThe);
    }
  }

  Future<void> _copy(String text, String what) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    context.showMessage(inLanguage('$what copied', '$what کپی شد'));
  }

  void _again() {
    _timer?.cancel();
    setState(() {
      _checkout = null;
      _choosing = null;
      _status = BalePayStatus.pending;
      _error = null;
      _pollFailures = 0;
      _notified = false;
      _opened = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final compact = MediaQuery.sizeOf(context).width < 560;
    return PanelScaffold(
      compact: compact,
      header: PanelHeader(
        icon: AppIcons.wallet,
        title: context.l10n.buyCreditsWithBale,
        subtitle: context.l10n.payInBaleAndTheCredits,
        onClose: () => Navigator.pop(context),
      ),
      body: ListView(
        padding: context.insets(const EdgeInsets.only(bottom: AppSpacing.lg)),
        children: [if (_checkout == null) ..._packs(context) else ..._progress(context, _checkout!)],
      ),
    );
  }

  // ----------------------------------------------------------------- packs

  List<Widget> _packs(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return [
      EyebrowLabel(context.l10n.chooseAPack),
      SizedBox(height: context.space(AppSpacing.sm)),
      QuietList(
        children: [
          for (final p in widget.info.packs)
            QuietTile(
              icon: AppIcons.creditCard,
              label: '${appDigits(groupDigits(p.credits))} ${appL10n.data('credits')}',
              subtitle: inLanguage(
                '${groupDigits(p.priceToman)} toman',
                '${appDigits(groupDigits(p.priceToman))} تومان',
              ),
              trailing: _choosing?.id == p.id
                  ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : const Icon(AppIcons.chevronForward),
              onTap: _choosing == null ? () => _start(p) : null,
            ),
        ],
      ),
      if (_error != null) ...[SizedBox(height: context.space(AppSpacing.sm)), _Notice(_error!, error: true)],
      SizedBox(height: context.space(AppSpacing.md)),
      Text(
        context.l10n.youWillBeTakenToBaleChat(
          widget.info.bot.isEmpty ? context.l10n.baleBotName : '@${widget.info.bot}',
        ),
        style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant, height: 1.4),
      ),
    ];
  }

  // -------------------------------------------------------------- progress

  List<Widget> _progress(BuildContext context, BaleCheckout c) {
    final scheme = Theme.of(context).colorScheme;
    final p = c.payment;
    final done = _status == BalePayStatus.credited;
    final expired = _status == BalePayStatus.expired;
    final waiting = !done && !expired;

    final (IconData icon, String title, String line, Color color) = switch (_status) {
      BalePayStatus.pending => (
        AppIcons.send,
        appL10n.data('Open the bot in Bale'),
        appL10n.data('Send the code below to the bot. It then sends you the invoice.'),
        scheme.primary,
      ),
      BalePayStatus.invoiced => (
        AppIcons.receiptText,
        appL10n.data('Pay the invoice in Bale'),
        inLanguage(
          'The bot sent you an invoice for ${groupDigits(p.priceToman)} toman. Pay it there.',
          'ربات صورت‌حسابی به مبلغ ${appDigits(groupDigits(p.priceToman))} تومان فرستاد. همان‌جا بپردازید.',
        ),
        scheme.primary,
      ),
      BalePayStatus.paid => (
        AppIcons.hourglass,
        appL10n.data('Payment received'),
        appL10n.data('Adding your credits. This takes a moment.'),
        scheme.primary,
      ),
      BalePayStatus.credited => (
        AppIcons.circleCheck,
        inLanguage('${groupDigits(p.credits)} credits added', '${appDigits(groupDigits(p.credits))} اعتبار افزوده شد'),
        appL10n.data('They are in your wallet now.'),
        AppColors.successOf(context),
      ),
      BalePayStatus.expired => (
        AppIcons.timerOff,
        appL10n.data('This payment expired'),
        appL10n.data('Nothing was charged. Start again to get a new code.'),
        scheme.error,
      ),
    };

    return [
      SoftCard(
        wash: true,
        padding: context.insets(const EdgeInsets.all(AppSpacing.md)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, color: color, size: context.iconSize(28)),
            const SizedBox(width: AppSpacing.sm + 2),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(fontSize: context.text.lead, fontWeight: context.weight(700)),
                  ),
                  SizedBox(height: context.space(2)),
                  Text(line, style: TextStyle(color: scheme.onSurfaceVariant, height: 1.35)),
                  const SizedBox(height: AppSpacing.xs + 2),
                  Text(
                    context.l10n.creditsToman(groupDigits(p.credits), groupDigits(p.priceToman)),
                    style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant),
                  ),
                ],
              ),
            ),
            if (waiting)
              Padding(
                padding: context.insets(const EdgeInsets.only(top: 4)),
                child: const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2)),
              ),
          ],
        ),
      ),
      if (_error != null) ...[SizedBox(height: context.space(AppSpacing.sm)), _Notice(_error!, error: true)],
      if (_status == BalePayStatus.pending) ...[
        SizedBox(height: context.space(AppSpacing.md)),
        EyebrowLabel(context.l10n.yourCode),
        const SizedBox(height: AppSpacing.xs + 2),
        SoftCard(
          padding: context.insets(const EdgeInsets.symmetric(horizontal: AppSpacing.md, vertical: AppSpacing.sm + 2)),
          child: Row(
            children: [
              Expanded(
                child: SelectableText(
                  c.code,
                  key: const Key('bale-code'),
                  style: TextStyle(
                    fontSize: context.text.title,
                    fontWeight: context.weight(700),
                    letterSpacing: 3,
                    fontFeatures: [const FontFeature.tabularFigures()],
                  ),
                ),
              ),
              IconButton(
                tooltip: context.l10n.copyCode,
                onPressed: () => _copy(c.code, context.l10n.code),
                icon: const Icon(AppIcons.copy),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.xs + 2),
        Text(
          context.l10n.oneTimeCodeSendOnlyTo(
            p.expiresAt == null ? '' : context.l10n.validUntilClock(_clock(p.expiresAt!)),
            c.bot.isEmpty ? context.l10n.theBot : '@${c.bot}',
          ),
          style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant, height: 1.4),
        ),
        SizedBox(height: context.space(AppSpacing.md)),
        FilledButton.icon(
          key: const Key('bale-open'),
          onPressed: _open,
          icon: Icon(AppIcons.externalLink, size: context.iconSize(18)),
          label: Text(_opened ? context.l10n.openBaleAgain : context.l10n.openBale),
        ),
        if (c.botUrl.isNotEmpty) ...[
          const SizedBox(height: AppSpacing.xs + 2),
          OutlinedButton.icon(
            onPressed: () => _copy(c.botUrl, context.l10n.link2),
            icon: Icon(AppIcons.link, size: context.iconSize(18)),
            label: Text(context.l10n.copyBotLink),
          ),
        ],
      ],
      if (done || expired) ...[
        SizedBox(height: context.space(AppSpacing.md)),
        if (done)
          FilledButton(onPressed: () => Navigator.pop(context), child: Text(context.l10n.done))
        else ...[
          FilledButton(onPressed: _again, child: Text(context.l10n.startAgain)),
        ],
      ] else ...[
        SizedBox(height: context.space(AppSpacing.md)),
        Text(
          context.l10n.youCanCloseThisOnceBale,
          style: TextStyle(fontSize: context.text.label, color: scheme.onSurfaceVariant, height: 1.4),
        ),
      ],
    ];
  }
}

String _clock(DateTime t) => appDigits(_clockText(t));

String _clockText(DateTime t) {
  final l = t.toLocal();
  return '${l.hour.toString().padLeft(2, '0')}:${l.minute.toString().padLeft(2, '0')}';
}

class _Notice extends StatelessWidget {
  const _Notice(this.text, {this.error = false});
  final String text;
  final bool error;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = error ? scheme.error : scheme.primary;
    return Container(
      padding: context.insets(const EdgeInsets.all(AppSpacing.sm + 2)),
      decoration: ShapeDecoration(
        color: color.withValues(alpha: .08),
        shape: context.style.shapeOf(context.corners(12), side: BorderSide(color: color.withValues(alpha: .25))),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(error ? AppIcons.circleAlert : AppIcons.info, size: context.iconSize(18), color: color),
          SizedBox(width: context.space(AppSpacing.sm)),
          Expanded(child: Text(text, style: const TextStyle(height: 1.35))),
        ],
      ),
    );
  }
}
