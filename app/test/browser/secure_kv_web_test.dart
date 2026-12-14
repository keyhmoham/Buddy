@TestOn('browser')
library;

import 'package:buddy/src/features/local_messenger/secure_kv_web.dart';
import 'package:flutter_test/flutter_test.dart';

// Run with: flutter test --platform chrome test/browser   (a real browser: WebCrypto and IndexedDB)
void main() {
  test('WebCrypto storage round-trips and returns null for what is not there', () async {
    final kv = createSecureKv();
    await kv.set('a', 'secret one');
    expect(await kv.get('a'), 'secret one');
    expect(await kv.get('nothing'), isNull);
    await kv.set('a', 'changed');
    expect(await kv.get('a'), 'changed');
    await kv.del('a');
    expect(await kv.get('a'), isNull);
  });
}
