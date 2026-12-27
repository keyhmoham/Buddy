import 'package:flutter/material.dart';

import '../../../core/l10n/l10n.dart';
import '../../../core/utils/billing_units.dart';
import '../../../core/utils/json_read.dart';
import '../../../design/theme/style_context.dart';
import '../../../design/tokens/app_icons.dart';
import '../../../design/widgets/app_amount_field.dart';
import '../../../design/widgets/app_form.dart';
import '../../../design/widgets/app_inputs.dart';
import '../../../design/widgets/app_password_field.dart';
import '../../../design/widgets/app_time_fields.dart';
import 'admin_calls.dart';

class ConfirmForm extends StatefulWidget {
  const ConfirmForm({super.key, 
    required this.initial,
    required this.icon,
    required this.title,
    required this.message,
    required this.submit,
    this.destructive = false,
    bool? needsCheck,
  }) : needsCheck = needsCheck ?? destructive;
  final Map<String, dynamic> initial;
  final IconData icon;
  final String title;
  final String message;
  final String submit;
  final bool destructive;
  final bool needsCheck;

  @override
  State<ConfirmForm> createState() => _ConfirmFormState();
}

class _ConfirmFormState extends State<ConfirmForm> {
  bool understood = false;

  @override
  Widget build(BuildContext context) => AppFormFrame(
        icon: widget.icon,
        title: widget.title,
        subtitle: widget.message,
        destructive: widget.destructive,
        submit: widget.submit,
        onSubmit: widget.needsCheck && !understood
            ? null
            : () => Navigator.pop(context, clean(widget.initial)),
        children: [
          if (widget.needsCheck)
            AppConfirmCheck(
                value: understood,
                onChanged: (v) => setState(() => understood = v),
                label: context.l10n.iUnderstandThisCannotBeUndone),
        ],
      );
}

class UserForm extends StatefulWidget {
  const UserForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<UserForm> createState() => _UserFormState();
}

class _UserFormState extends State<UserForm> {
  final formKey = GlobalKey<FormState>();
  late final Map<String, dynamic> profile = asJsonMap(widget.initial['profile']);
  late final first = TextEditingController(
      text: '${profile['firstName'] ?? profile['first_name'] ?? ''}');
  late final last = TextEditingController(
      text: '${profile['lastName'] ?? profile['last_name'] ?? ''}');
  late final handle =
      TextEditingController(text: '${widget.initial['handle'] ?? ''}');
  late final email =
      TextEditingController(text: '${widget.initial['email'] ?? ''}');
  late String role = '${widget.initial['role'] ?? ''}' == 'admin' ||
          widget.initial['is_admin'] == true
      ? 'admin'
      : 'user';
  late String status = '${widget.initial['status'] ?? 'active'}' == 'disabled'
      ? 'disabled'
      : 'active';
  late bool hireable = profile['hireable'] == true;
  late String market = switch ('${profile['marketStatus'] ?? 'pending'}') {
    'approved' => 'approved',
    'rejected' || 'denied' => 'rejected',
    _ => 'pending',
  };

  @override
  void dispose() {
    for (final c in [first, last, handle, email]) {
      c.dispose();
    }
    super.dispose();
  }

  void submit() {
    if (!(formKey.currentState?.validate() ?? false)) return;
    final i = widget.initial;
    final body = <String, dynamic>{'account': i['account']};
    void put(String key, String value, dynamic was) {
      if (value.trim() != '${was ?? ''}'.trim()) body[key] = value.trim();
    }

    put('handle', handle.text.replaceFirst(RegExp(r'^@+'), ''), i['handle']);
    put('email', email.text, i['email']);
    final wasAdmin = '${i['role'] ?? ''}' == 'admin' || i['is_admin'] == true;
    if ((role == 'admin') != wasAdmin) body['role'] = role;
    if (status !=
        ('${i['status'] ?? 'active'}' == 'disabled' ? 'disabled' : 'active')) {
      body['status'] = status;
    }
    final nextProfile = <String, dynamic>{};
    if (first.text.trim() !=
        '${profile['firstName'] ?? profile['first_name'] ?? ''}') {
      nextProfile['firstName'] = first.text.trim();
    }
    if (last.text.trim() !=
        '${profile['lastName'] ?? profile['last_name'] ?? ''}') {
      nextProfile['lastName'] = last.text.trim();
    }
    if (hireable != (profile['hireable'] == true)) {
      nextProfile['hireable'] = hireable;
    }
    if (hireable && market != '${profile['marketStatus'] ?? 'pending'}') {
      nextProfile['marketStatus'] = market;
    }
    if (nextProfile.isNotEmpty) body['profile'] = nextProfile;
    Navigator.pop(context, body);
  }

  @override
  Widget build(BuildContext context) {
    final name = [first.text, last.text].where((x) => x.trim().isNotEmpty);
    return AppFormFrame(
      formKey: formKey,
      icon: AppIcons.userRoundCog,
      title: context.l10n.editName(name.isEmpty ? '@${handle.text}' : name.join(' ')),
      subtitle: context.l10n.identityRoleAndAccessOnlyWhat,
      submit: context.l10n.saveChanges,
      onSubmit: submit,
      children: [
        Row(children: [
          Expanded(
              child: TextFormField(
                  controller: first,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: context.l10n.firstName))),
          SizedBox(width: context.space(12)),
          Expanded(
              child: TextFormField(
                  controller: last,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(labelText: context.l10n.lastName))),
        ]),
        Column(children: [
          TextFormField(
            controller: handle,
            decoration: InputDecoration(
                labelText: context.l10n.username,
                prefixIcon: const Icon(AppIcons.at)),
            validator: (v) =>
                (v ?? '').trim().isEmpty ? context.l10n.aUsernameIsRequired : null,
          ),
          SizedBox(height: context.space(12)),
          TextFormField(
            controller: email,
            keyboardType: TextInputType.emailAddress,
            decoration: InputDecoration(
                labelText: context.l10n.email,
                prefixIcon: const Icon(AppIcons.mail)),
            validator: (v) {
              final t = (v ?? '').trim();
              return t.isNotEmpty && !RegExp(r'^\S+@\S+\.\S+$').hasMatch(t)
                  ? context.l10n.enterAValidEmailAddress
                  : null;
            },
          ),
        ]),
        AppSegmentedField<String>(
          label: context.l10n.role,
          value: role,
          onChanged: (v) => setState(() => role = v),
          choices: [
            AppChoice('user', context.l10n.member,
                icon: AppIcons.person,
                hint: context.l10n.usesThePlatformNoAccessTo),
            AppChoice('admin', context.l10n.administrator,
                icon: AppIcons.shieldUser,
                hint:
                    context.l10n.fullAccessToThisConsoleEvery),
          ],
        ),
        AppSegmentedField<String>(
          label: context.l10n.access,
          value: status,
          onChanged: (v) => setState(() => status = v),
          choices: [
            AppChoice('active', context.l10n.canSignIn, icon: AppIcons.lockOpen),
            AppChoice('disabled', context.l10n.blocked,
                icon: AppIcons.blocked,
                hint: context.l10n.signInIsRefusedTheirData),
          ],
        ),
        Column(children: [
          AppSwitchCard(
            icon: AppIcons.idCard,
            title: context.l10n.listedForHire,
            subtitle: context.l10n.shownInTheTalentDirectoryOnce,
            value: hireable,
            onChanged: (v) => setState(() => hireable = v),
          ),
          if (hireable) ...[
            SizedBox(height: context.space(14)),
            AppSegmentedField<String>(
              label: context.l10n.talentReview,
              value: market,
              onChanged: (v) => setState(() => market = v),
              choices: [
                AppChoice('pending', context.l10n.pending,
                    icon: AppIcons.hourglass),
                AppChoice('approved', context.l10n.approved,
                    icon: AppIcons.badgeCheck),
                AppChoice('rejected', context.l10n.denied, icon: AppIcons.blocked),
              ],
            ),
          ],
        ]),
      ],
    );
  }
}

class PasswordForm extends StatefulWidget {
  const PasswordForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<PasswordForm> createState() => _PasswordFormState();
}

class _PasswordFormState extends State<PasswordForm> {
  final formKey = GlobalKey<FormState>();
  final password = TextEditingController();

  @override
  void dispose() {
    password.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.initial['_name'] ?? ''}';
    return AppFormFrame(
      formKey: formKey,
      icon: AppIcons.rectangleEllipsis,
      title: context.l10n.setANewPassword,
      subtitle:
          context.l10n.signsInWithItFromNowOn(name.isEmpty ? context.l10n.theUser : name),
      submit: context.l10n.setPassword,
      onSubmit: () {
        if (!(formKey.currentState?.validate() ?? false)) return;
        Navigator.pop(context,
            {'account': widget.initial['account'], 'password': password.text});
      },
      children: [AppPasswordField(controller: password)],
    );
  }
}

class GrantForm extends StatefulWidget {
  const GrantForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<GrantForm> createState() => _GrantFormState();
}

class _GrantFormState extends State<GrantForm> {
  double credits = 500;
  String reason = 'Support credit';
  final note = TextEditingController();
  DateTime? expires;

  static const reasons = [
    AppChoice('Welcome bonus', 'Welcome bonus',
        icon: AppIcons.partyPopper),
    AppChoice('Support credit', 'Support credit',
        icon: AppIcons.headset),
    AppChoice('Refund', 'Refund', icon: AppIcons.undo2),
    AppChoice('Promotion', 'Promotion', icon: AppIcons.megaphone),
    AppChoice('Testing', 'Testing', icon: AppIcons.flaskConical),
    AppChoice('Other', 'Other', icon: AppIcons.moreHorizontal),
  ];

  @override
  void dispose() {
    note.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final name = '${widget.initial['_name'] ?? ''}';
    return AppFormFrame(
      icon: AppIcons.creditCard,
      title: context.l10n.grantCredits,
      subtitle:
          context.l10n.addedToWalletRightAway(name.isEmpty ? context.l10n.thisWallet : context.l10n.namesWallet(name)),
      submit: context.l10n.grantCredits2(compactDecimal(credits)),
      onSubmit: credits <= 0 || (reason == 'Other' && note.text.trim().isEmpty)
          ? null
          : () {
              final text = [
                if (reason != 'Other') reason,
                if (note.text.trim().isNotEmpty) note.text.trim(),
              ].join(' — ');
              Navigator.pop(context, {
                'target': widget.initial['target'],
                'amount': creditsToLedger(credits),
                'reason': text,
                if (expires != null)
                  'expires_at': DateTime.utc(expires!.year, expires!.month,
                          expires!.day, 23, 59, 59)
                      .toIso8601String(),
              });
            },
      children: [
        AppAmountField(
          label: context.l10n.amount,
          hint: context.l10n.ofUsage(formatLedgerUsd(creditsToLedger(credits))),
          value: credits,
          min: 0,
          max: 10000,
          step: 50,
          decimals: 0,
          unit: 'credits',
          presets: const [100, 500, 1000, 2500, 5000, 10000],
          format: (v) => '${compactDecimal(v)} ${appL10n.data('credits')}',
          presetLabel: (v) => compactDecimal(v),
          onChanged: (v) => setState(() => credits = v),
        ),
        AppChoiceField<String>(
          label: context.l10n.reason,
          hint: context.l10n.shownOnTheUserSWallet,
          choices: reasons,
          value: reason,
          onChanged: (v) => setState(() => reason = v),
        ),
        TextField(
          controller: note,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
              labelText:
                  reason == 'Other' ? context.l10n.describeTheReason : context.l10n.noteOptional,
              prefixIcon: const Icon(AppIcons.textAlignStart)),
        ),
        AppExpiryField(
          label: context.l10n.expires,
          hint: context.l10n.unusedGrantedCreditsDisappearAfterThis,
          value: expires,
          onChanged: (v) => setState(() => expires = v),
        ),
      ],
    );
  }
}

class BudgetForm extends StatefulWidget {
  const BudgetForm({super.key, required this.initial});
  final Map<String, dynamic> initial;
  @override
  State<BudgetForm> createState() => _BudgetFormState();
}

class _BudgetFormState extends State<BudgetForm> {
  late double credits =
      ledgerToCredits(asJsonNum(widget.initial['_cap'])).toDouble();

  @override
  Widget build(BuildContext context) {
    final spent = ledgerToCredits(asJsonNum(widget.initial['_spent']));
    final scheme = Theme.of(context).colorScheme;
    return AppFormFrame(
      icon: AppIcons.piggyBank,
      title: context.l10n.projectBudget,
      subtitle:
          context.l10n.workStopsWhenTheProjectHas,
      submit: credits == 0 ? context.l10n.removeLimit : context.l10n.saveBudget,
      onSubmit: () => Navigator.pop(context, {
        'space': widget.initial['space'],
        'cap': creditsToLedger(credits),
      }),
      children: [
        AppAmountField(
          label: context.l10n.spendingLimit,
          hint: credits == 0
              ? context.l10n.noLimit2
              : '≈ ${formatLedgerUsd(creditsToLedger(credits))}',
          value: credits,
          max: 50000,
          step: 100,
          decimals: 0,
          unit: 'credits',
          presets: const [0, 1000, 5000, 10000, 25000, 50000],
          presetLabel: (v) => v == 0 ? context.l10n.noLimit2 : compactDecimal(v),
          format: (v) => v == 0 ? context.l10n.noLimit2 : '${compactDecimal(v)} ${appL10n.data('credits')}',
          onChanged: (v) => setState(() => credits = v),
        ),
        if (spent > 0)
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AppFieldLabel(context.l10n.spentSoFar,
                hint: credits == 0
                    ? '${compactDecimal(spent)} ${appL10n.data('credits')}'
                    : context.l10n.ofCredits(compactDecimal(spent), compactDecimal(credits))),
            AppMeter(
                value: credits == 0 ? 0 : spent / credits,
                color: credits > 0 && spent >= credits
                    ? scheme.error
                    : scheme.primary),
          ]),
      ],
    );
  }
}
