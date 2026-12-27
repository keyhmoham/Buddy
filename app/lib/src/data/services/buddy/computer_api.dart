import '../../../core/l10n/l10n.dart';
import '../../../core/utils/json_read.dart';
import '../../../domain/models/computer.dart';
import 'buddy_api.dart';

/// A space's computer, its desktop, and the pages published from it.
mixin ComputerApi on BuddyApi {
  /// The computer of a space, after [operation]: `status` only looks,
  /// `provision` starts it, `sleep` stops it, `replace` builds it anew.
  Future<ComputerInfo> computer(String space, {String operation = 'status'}) async => ComputerInfo.fromJson(
    asJsonMap(
      await invokeAction(
        'spaces',
        'computer',
        body: {'space': space, 'operation': operation},
        timeout: operation == 'status' ? const Duration(seconds: 60) : const Duration(minutes: 10),
      ),
    ),
  );

  /// Says that someone looks at the computer, so it does not fall asleep.
  Future<void> keepComputerAwake(String space) => invokeAction(
    'spaces',
    'computer',
    body: {'space': space, 'operation': 'keepalive'},
    timeout: const Duration(seconds: 30),
  );

  /// The desktop, started if it does not run (which wakes the computer).
  Future<ComputerDesktop> startDesktop(String space) async {
    final m = asJsonMap(
      await invokeAction('spaces', 'desktop_install', body: {'space': space}, timeout: const Duration(minutes: 5)),
    );
    final page = '${m['viewer'] ?? m['url'] ?? ''}';
    if (page.isEmpty) throw StateError(appL10n.theDesktopDidNotSayWhere);
    return ComputerDesktop(page: page, password: '${m['password'] ?? ''}');
  }

  /// The pages people and agents published from the computer.
  Future<List<PublishedPreview>> previews(String space) async {
    final listed = asJsonMap(
      await invokeAction('spaces', 'proxy_list', body: {'space': space}, timeout: const Duration(minutes: 1)),
    );
    return [
      for (final m in asJsonMaps(listed['proxies'] ?? listed['previews'])) PublishedPreview.fromJson(m),
    ].where((p) => p.kind == 'preview').toList();
  }

  /// Gives what is served on [port] a link.
  Future<PublishedPreview> publishPreview(String space, int port, {String title = ''}) async {
    final m = asJsonMap(
      await invokeAction(
        'spaces',
        'proxy_create',
        body: {'space': space, 'port': port, if (title.isNotEmpty) 'title': title},
        // Publishing wakes the computer when it sleeps.
        timeout: const Duration(minutes: 5),
      ),
    );
    return PublishedPreview.fromJson({...m, 'id': m['proxy_id'] ?? m['id']});
  }

  Future<void> removePreview(String id) => invokeAction('spaces', 'proxy_delete', body: {'proxy': id});

  /// Makes a published page answer: wakes the computer and starts its app
  /// again when needed.
  Future<({bool ready, bool canStart, String log})> preparePreview(String id) async {
    final m = asJsonMap(
      // Waking takes seconds; an app started again can take minutes.
      await invokeAction('spaces', 'proxy_open', body: {'proxy': id}, timeout: const Duration(minutes: 5)),
    );
    return (ready: m['ready'] != false, canStart: m['can_start'] == true, log: '${m['log'] ?? ''}');
  }
}
