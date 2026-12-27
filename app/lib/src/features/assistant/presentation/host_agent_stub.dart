import '../../../data/services/buddy_service.dart';

/// No host agent where there is no desktop.
class HostAgent {
  HostAgent(BuddyService _);

  static bool get supported => false;
  bool get running => false;
  String get hostId => '';
  List<String> get folders => const [];

  Future<bool> allowed() async => false;
  Future<void> restore() async {}
  Future<void> start(List<String> folders) async {}
  Future<void> stop() async {}
}
