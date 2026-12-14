import 'package:buddy/src/features/local_messenger/local_aware_agent_api.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only the key of a chat on this device is recognised', () {
    const id = 'lc_0123456789abcdef0123456789abcdef';
    expect(LocalAwareAgentApi.chatOf('messenger:bluesky:$id'), id);
    expect(LocalAwareAgentApi.chatOf('messenger:whatsapp:!room:example.org'), isNull);
    expect(LocalAwareAgentApi.chatOf('messenger:bluesky:lc_xyz'), isNull);
    expect(LocalAwareAgentApi.chatOf('space:thing'), isNull);
  });
}
