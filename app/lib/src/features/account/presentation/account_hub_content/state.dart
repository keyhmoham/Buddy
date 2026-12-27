part of '../account_hub_content.dart';

/// What the parts of this page share: its state, and the steps one part takes
/// for another.
abstract class _AccountHubContentBase extends State<AccountHubContent> {
  Widget _balanceCard({
    required dynamic balance,
    required dynamic locked,
    required dynamic bought,
    required dynamic spent,
  });
}
