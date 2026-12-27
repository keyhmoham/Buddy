import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';

class PayoutForm extends StatefulWidget {
  const PayoutForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<PayoutForm> createState() => _PayoutFormState();
}

class _PayoutFormState extends State<PayoutForm> {
  late String status =
      '${widget.initial['status']}' == 'rejected' ? 'rejected' : 'paid';
  final reference = TextEditingController();
  final note = TextEditingController();
  String reason = 'Payment details are invalid';

  static const reasons = [
    AppChoice('Payment details are invalid', 'Invalid details'),
    AppChoice('Requested by the creator', 'Creator asked'),
    AppChoice('Suspicious activity', 'Suspicious'),
    AppChoice('Other', 'Other'),
  ];

  @override
  void dispose() {
    reference.dispose();
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final id = '${widget.initial['payout_id']}';
    final amount = widget.initial['_amount'];
    final name = '${widget.initial['_name'] ?? ''}';
    final paid = status == 'paid';
    return AppFormFrame(
      icon: paid ? AppIcons.badgeDollarSign : AppIcons.ban,
      destructive: !paid,
      title: '${amount == null ? 'Payout' : formatLedgerUsd(asJsonNum(amount))}'
          '${name.isEmpty ? '' : ' to @$name'}',
      subtitle: paid
          ? context.l10n.payTheCreatorOutsideBuddyFirst
          : context.l10n.theReservedAmountGoesBackTo,
      submit: paid ? context.l10n.markPaid : context.l10n.rejectAndReturnFunds,
      onSubmit: paid && reference.text.trim().isEmpty
          ? null
          : () => Navigator.pop(context, {
                'payout_id': widget.initial['payout_id'],
                'resolution_id': '$id-$status',
                'status': status,
                if (paid) 'provider_reference': reference.text.trim(),
                if (!paid)
                  'reason': [
                    if (reason != 'Other') reason,
                    if (note.text.trim().isNotEmpty) note.text.trim(),
                  ].join(' — '),
              }),
      children: [
        AppSegmentedField<String>(
          label: context.l10n.outcome,
          value: status,
          onChanged: (v) => setState(() => status = v),
          choices: [
            AppChoice('paid', context.l10n.paid, icon: AppIcons.circleCheck),
            AppChoice('rejected', context.l10n.rejected, icon: AppIcons.undo2),
          ],
        ),
        if (paid)
          TextField(
            controller: reference,
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
                labelText: context.l10n.transferReference,
                helperText:
                    context.l10n.theConfirmationNumberFromYourBank,
                prefixIcon: const Icon(AppIcons.receiptText)),
          )
        else ...[
          AppChoiceField<String>(
            label: context.l10n.why,
            hint: context.l10n.theCreatorSeesThisReason,
            choices: reasons,
            value: reason,
            onChanged: (v) => setState(() => reason = v),
          ),
          TextField(
            controller: note,
            minLines: 2,
            maxLines: 4,
            decoration: InputDecoration(
                labelText: reason == 'Other' ? context.l10n.reason : context.l10n.noteOptional,
                alignLabelWithHint: true),
          ),
        ],
      ],
    );
  }
}
