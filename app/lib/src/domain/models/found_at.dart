import 'messenger_find.dart';

/// An answer and where it came from.
class FoundAt {
  const FoundAt(this.source, this.hit);
  final FindSource source;
  final Found hit;
}

/// One place a search can go: an account of the person on a network, or a network that answers without one.
class FindSource {
  const FindSource({required this.platform, required this.name, required this.offers, this.login = ''});
  final String platform;

  /// The account's id; empty when the network is searched without an account.
  final String login;

  /// The account's own name where the person has several on the network, else the network's.
  final String name;
  final List<FindOffer> offers;

  String get key => '$platform|$login';

  /// Whether everything it offers has to be turned on by hand.
  bool get onlyRisky => offers.every((o) => o.risky);
}
