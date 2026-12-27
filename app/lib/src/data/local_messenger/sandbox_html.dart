import 'dart:convert';

import 'package:crypto/crypto.dart' as crypto;

String _cspHash(String script) => "'sha256-${base64Encode(crypto.sha256.convert(utf8.encode(script)).bytes)}'";

/// The page a sandbox loads: the runtime and one plugin as two inline scripts, each allowed by the
/// hash of its exact text, and a policy that allows nothing else — no network (`connect-src 'none'`),
/// no frames, no forms, no `eval`, no other script. [runtime] is the sandbox runtime
/// (`assets/local_messenger/runtime.js`, the same file the Expo client ships).
String sandboxHtml(String runtime, String pluginSource, {bool wasm = false}) {
  // The HTML parser turns CR / CRLF into LF before the hash is taken, and `<!--` or `</script` would end the script early.
  final text = pluginSource
      .replaceAll(RegExp(r'\r\n?'), '\n')
      .replaceAllMapped(RegExp('</script', caseSensitive: false), (_) => '<\\/script')
      .replaceAll('<!--', '<\\!--');
  final plugin = '$text\n;window.__decillionReady();';
  final csp =
      "default-src 'none'; script-src ${_cspHash(runtime)} ${_cspHash(plugin)}${wasm ? " 'wasm-unsafe-eval'" : ''}; "
      "connect-src 'none'; img-src data:; form-action 'none'; base-uri 'none'; frame-src 'none'";
  return '<!doctype html><html><head><meta charset="utf-8"><meta http-equiv="Content-Security-Policy" content="$csp"></head>'
      '<body><script>$runtime</script><script>$plugin</script></body></html>';
}
