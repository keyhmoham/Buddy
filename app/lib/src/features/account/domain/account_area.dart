import 'package:flutter/material.dart';
import '../../../core/l10n/l10n.dart';
import '../../../design/tokens/app_icons.dart';

class AccountCall {
  const AccountCall(this.namespace, this.action, [this.body = const {}]);
  final String namespace;
  final String action;
  final Map<String, dynamic> body;
  String get label => '$namespace.$action';
}

/// The account panels of the profile menu. Each opens on its own as a modal
/// panel (a bottom sheet on phones, a floating window on wider screens).
enum AccountArea {
  invitations(
      'Invitations',
      AppIcons.mail,
      'Project invitations waiting for you',
      [AccountCall('spaces', 'invitations_list')], {'invitations'}),
  wallet('Wallet', AppIcons.wallet,
      'Balance, activity, top-ups and project usage', [
    AccountCall('finance', 'account'),
    AccountCall('finance', 'wallet_get'),
    AccountCall('finance', 'purchases_mine'),
    AccountCall('finance', 'credit_requests_mine'),
    AccountCall('usage', 'projects'),
  ], {'wallet'}),
  usage('Usage', AppIcons.chartLine,
      'Project spend, events and model token accounting', [
    AccountCall('usage', 'projects'),
  ], {'wallet'}),
  account(
      'Account',
      AppIcons.shield,
      'Sign-in identity, password and account controls',
      [AccountCall('auth', 'me'), AccountCall('auth', 'config')]);

  const AccountArea(this._label, this.icon, this._description, this.loads, [this.follows = const {}]);
  final String _label;
  String get label => appL10n.data(_label);
  final IconData icon;
  final String _description;
  String get description => appL10n.data(_description);
  final List<AccountCall> loads;

  /// What the node announces when an answer of [loads] changed.
  final Set<String> follows;
}
