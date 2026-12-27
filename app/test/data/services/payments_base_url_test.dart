import 'package:flutter_test/flutter_test.dart';
import 'package:buddy/src/core/network/node_config.dart';

void main() {
  // The tests run on the VM, not the web: there is no page origin to be "same" as.
  test('a native build has no Bale payments unless it is given a gateway', () {
    expect(resolvePaymentsBaseUrl(configured: ''), isNull);
    expect(resolvePaymentsBaseUrl(configured: 'same-origin'), isNull);
  });

  test('a URL is used as given, without trailing slashes', () {
    expect(resolvePaymentsBaseUrl(configured: 'https://buddy.example//'), 'https://buddy.example');
    expect(resolvePaymentsBaseUrl(configured: ' http://10.0.2.2:8480 '), 'http://10.0.2.2:8480');
  });

  test('off turns Bale payments off', () {
    expect(resolvePaymentsBaseUrl(configured: 'off'), isNull);
    expect(resolvePaymentsBaseUrl(configured: 'none'), isNull);
  });
}
