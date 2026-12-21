import 'package:buddy/src/core/network/image_load_error.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('a failed picture says why, without an address or token', () {
    expect(imageFailure(const ImageLoadError('https://n/x?token=secret', 503, 'HTTP 503')), 'HTTP 503');
    expect(imageFailure(const ImageLoadError('u', 200, 'cannot decode 120 bytes')), '200 · cannot decode 120 bytes');
    final t = imageFailure(Exception('HTTP 502, uri = https://n/v1/messenger/media/abc?token=secret'));
    expect(t.contains('secret'), isFalse);
    expect(t.contains('https'), isFalse);
    expect(t, contains('502'));
  });
}
