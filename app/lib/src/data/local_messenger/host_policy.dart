import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart' as crypto;
import 'package:cryptography/cryptography.dart';

import 'protocol.dart';

/// [host] against patterns that are exact (`bsky.social`) or a suffix (`*.bsky.network`: any depth, never the bare domain).
bool hostMatches(String host, Iterable<String> patterns) {
  final h = host.toLowerCase();
  return patterns.any((p) {
    final q = p.toLowerCase();
    return q.startsWith('*.') ? h.endsWith(q.substring(1)) && h.length > q.length - 1 : h == q;
  });
}

final _dns = RegExp(r'^[a-z0-9]([a-z0-9-]*[a-z0-9])?(\.[a-z0-9]([a-z0-9-]*[a-z0-9])?)+$');
final _numeric = RegExp(r'^\d+(\.\d+)*$');
final _internal = RegExp(r'\.(local|localhost|internal|lan|home|corp|intranet|test|invalid|example)$');

/// A host a plugin may ask to be allowed (for a server the person typed): a public DNS name. Never an IP
/// literal, `localhost`, a single-label name or an internal suffix. A name check: a public name that
/// resolves to a private address is not caught on the device (DNS is the OS's).
bool isPublicHost(String host) {
  final h = host.toLowerCase();
  if (!_dns.hasMatch(h)) return false; // also rejects IPv6 and ports
  if (_numeric.hasMatch(h)) return false;
  return !_internal.hasMatch(h);
}

class ParsedUrl {
  const ParsedUrl(this.protocol, this.host, this.origin);
  final String protocol;
  final String host;
  final String origin;
}

ParsedUrl? parseUrl(String raw) {
  final m = RegExp(r'^(https|wss)://([^/?#@\s]+)(?:[/?#]|$)', caseSensitive: false).firstMatch(raw);
  if (m == null) return null; // userinfo (`user@host`) is refused: `@` is not allowed in the authority
  final authority = m.group(2)!;
  final host = authority.replaceFirst(RegExp(r':\d+$'), '').toLowerCase();
  if (host.contains(':') || host.contains('[')) return null;
  final proto = m.group(1)!.toLowerCase();
  return ParsedUrl(proto, host, '$proto://${authority.toLowerCase()}');
}

/// What a network request may reach: its manifest's hosts, plus origins the person typed that the plugin was allowed to add.
class NetPolicy {
  NetPolicy({required this.net, required this.dynamicHosts});
  final List<String> net;
  final bool dynamicHosts;
  final Set<String> _extra = {};

  String allow(String raw) {
    if (!dynamicHosts) throw StateError('this plugin may not add hosts');
    final u = parseUrl(raw);
    if (u == null || !isPublicHost(u.host)) throw StateError('not a public https address');
    _extra.add(u.host);
    return u.host;
  }

  /// Throws unless the URL is https / wss (as [wantWs] says) to an allowed host.
  ParsedUrl check(String raw, {required bool wantWs}) {
    final u = parseUrl(raw);
    if (u == null) throw StateError('only https and wss addresses are allowed');
    if (!wantWs && u.protocol != 'https') throw StateError('fetch needs https');
    if (wantWs && u.protocol != 'wss') throw StateError('a socket needs wss');
    if (!hostMatches(u.host, net) && !_extra.contains(u.host)) {
      throw StateError('${u.host} is not allowed for this plugin');
    }
    return u;
  }
}

// ── integrity and signature ──
String sha256Hex(String text) => crypto.sha256.convert(utf8.encode(text)).toString();

/// What a release key signs: the manifest and the source's hash together, so neither can be swapped alone.
Uint8List bundleDigest(Map<String, dynamic> manifest, String sourceSha256) => Uint8List.fromList(
  crypto.sha256.convert(utf8.encode('decillion-plugin/v1\n${jsonEncode(manifest)}\n$sourceSha256')).bytes,
);

Uint8List _unhex(String s) =>
    Uint8List.fromList([for (var i = 0; i + 1 < s.length; i += 2) int.parse(s.substring(i, i + 2), radix: 16)]);

enum TrustFailure { hash, signatureMissing, signature, network }

/// Whether a bundle may run. The source must match its hash. A bundle shipped inside the app is trusted by that
/// (it is the app's own code); one that arrived any other way must carry an Ed25519 signature by a release key
/// the app was built with. Null: it may run.
Future<TrustFailure?> verifyBundle(PluginBundle b, List<String> trustedKeys) async {
  if (sha256Hex(b.source) != b.sha256) return TrustFailure.hash;
  if (b.bundled) return null;
  final sig = b.signature;
  if (sig == null || sig.isEmpty) return TrustFailure.signatureMissing;
  final digest = bundleDigest(b.manifest.raw, b.sha256);
  for (final key in trustedKeys) {
    try {
      final ok = await Ed25519().verify(
        digest,
        signature: Signature(_unhex(sig), publicKey: SimplePublicKey(_unhex(key), type: KeyPairType.ed25519)),
      );
      if (ok) return null;
    } catch (_) {
      // a malformed key or signature is a failed one
    }
  }
  return TrustFailure.signature;
}
