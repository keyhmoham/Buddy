import 'dart:convert';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/utils/json_read.dart';
import '../../../data/providers.dart';
import '../../../domain/models/tool_models.dart';
import 'tools_api.dart';

/// The program an app brings for its own screen.
final appFrontendProvider = FutureProvider.autoDispose.family<({String source, String? version}), String>((
  ref,
  bot,
) async {
  final bundle = asJsonMap(jsonDecode(await ref.watch(buddyServiceProvider).fetchBotFrontend(bot)));
  final version = asJsonMap(bundle['manifest'])['version'];
  return (source: '${bundle['source'] ?? ''}', version: version == null ? null : '$version');
});

/// Whether the person is signed in to an app of a space, which is the node's
/// to say.
final toolConnectionProvider = FutureProvider.autoDispose
    .family<({String auth, bool connected, String name}), ({String bot, String space})>((ref, of) {
      ref.follow(const {'connections'});
      return ref.watch(buddyServiceProvider).toolConnection(of.bot, of.space);
    });

/// What an app is made of: its backend and its frontend.
final toolInfoProvider = FutureProvider.autoDispose.family<ToolInfo, String>(
  (ref, bot) => ToolsApi.of(ref.watch(buddyServiceProvider)).get(bot),
);
