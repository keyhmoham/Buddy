import 'package:buddy/src/core/network/fetch_retry.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  const fast = Duration(milliseconds: 1);

  test('a busy node is asked again and the picture arrives', () async {
    var n = 0;
    final c = MockClient((r) async => ++n < 3 ? http.Response('', 503) : http.Response.bytes([1, 2], 200));
    final r = await getWithRetry('https://n/m', client: c, pause: fast);
    expect(r.statusCode, 200);
    expect(n, 3);
  });

  test('a network error is retried, an empty 200 too', () async {
    var n = 0;
    final c = MockClient((r) async {
      n++;
      if (n == 1) throw http.ClientException('reset');
      if (n == 2) return http.Response.bytes([], 200);
      return http.Response.bytes([9], 200);
    });
    expect((await getWithRetry('https://n/m', client: c, pause: fast)).bodyBytes, [9]);
  });

  test('a permanent answer is returned at once, and a node that stays down gives up', () async {
    var n = 0;
    final nf = MockClient((r) async {
      n++;
      return http.Response('', 404);
    });
    expect((await getWithRetry('https://n/m', client: nf, pause: fast)).statusCode, 404);
    expect(n, 1);
    n = 0;
    final down = MockClient((r) async {
      n++;
      return http.Response('', 502);
    });
    expect((await getWithRetry('https://n/m', client: down, pause: fast)).statusCode, 502);
    expect(n, 3);
  });

  test('at most four limited reads run at once and all finish', () async {
    var live = 0, peak = 0;
    final c = MockClient((r) async {
      live++;
      peak = live > peak ? live : peak;
      await Future<void>.delayed(const Duration(milliseconds: 5));
      live--;
      return http.Response.bytes([1], 200);
    });
    final rs = await Future.wait([for (var i = 0; i < 20; i++) getWithRetry('https://n/$i', client: c, limit: true)]);
    expect(rs.every((r) => r.statusCode == 200), isTrue);
    expect(peak, lessThanOrEqualTo(4));
  });
}
