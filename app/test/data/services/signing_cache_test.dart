import 'package:buddy/src/core/network/api_client.dart';
import 'package:buddy/src/core/network/session_store.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('one signer is kept for as long as the key is the same', () {
    final seed = '11' * 32;
    final client = BuddyApiClient(
      baseUrl: 'https://n',
      session: Session(token: 't', accountId: 'a', handle: 'h', publicKey: '', privateKey: seed + '22' * 32),
    );
    final a = client.signer;
    expect(identical(a, client.signer), isTrue);
    client.session = Session(token: 't', accountId: 'a', handle: 'h', publicKey: '', privateKey: '33' * 32 + '44' * 32);
    expect(identical(a, client.signer), isFalse);
  });
}
