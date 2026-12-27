import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';

/// The pictures the tools were given, by tool (bot) id, as the workspace's
/// bots were last read.
final toolPicturesProvider = NotifierProvider<ToolPictures, Map<String, String>>(ToolPictures.new);

class ToolPictures extends Notifier<Map<String, String>> {
  @override
  Map<String, String> build() {
    ref.watch(accountIdProvider);
    return const {};
  }

  /// Records [avatars] (bot id → picture), keeping others.
  void remember(Map<String, String> avatars) {
    final next = {...state, ...avatars}..removeWhere((_, avatar) => avatar.isEmpty);
    if (!mapEquals(next, state)) state = next;
  }
}
