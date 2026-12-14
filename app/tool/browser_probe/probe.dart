import 'dart:async';
import 'dart:js_interop';
import 'package:buddy/src/features/local_messenger/rpc.dart';
import 'package:buddy/src/features/local_messenger/runtime_source.dart';
import 'package:buddy/src/features/local_messenger/sandbox_html.dart';
import 'package:buddy/src/features/local_messenger/sandbox_web.dart';
import 'package:buddy/src/features/local_messenger/secure_kv_web.dart';
import 'package:web/web.dart' as web;

const plugin = r'''
Decillion.register({
  connect: function () { return Decillion.store.set("session", "s1").then(function(){ return fetch("https://allowed.example.org/ping", {method:"POST", body:"hi"}).then(function(r){return r.text().then(function(t){return {status:r.status,text:t};});}); }); },
  escape: function () { var out = {};
    try { new Function("return 1")(); out.fn = "allowed"; } catch (e) { out.fn = "blocked"; }
    try { out.parent = typeof window.parent.document.body; } catch (e) { out.parent = "blocked"; }
    try { out.ls = typeof localStorage; } catch (e) { out.ls = "blocked"; }
    return out; }
});
''';

void log(String s) { web.document.body!.append(web.document.createElement('pre')..textContent = s); }

Future<void> main() async {
  final t = createSandbox(sandboxHtml(runtimeSource, plugin));
  final ready = Completer<void>();
  final rpc = RpcPeer(t, (m, p) async {
    if (m == 'net.fetch') return {'status': 201, 'statusText': 'C', 'headers': <String, String>{}, 'bodyB64': 'cG9uZw=='};
    if (m == 'store.set') return null;
    throw StateError('x');
  }, (n, d) { if (n == 'ready') ready.complete(); });
  await ready.future.timeout(const Duration(seconds: 5));
  log('READY');
  log('CONNECT ${await rpc.request<Object?>('connect', {})}');
  log('ESCAPE ${await rpc.request<Object?>('escape', {})}');
  final kv = createSecureKv();
  await kv.set('a', 'secret');
  log('KV ${await kv.get('a')} ${web.window.localStorage.getItem('decillion.lm.a')?.length}');
  log('DONE');
}
