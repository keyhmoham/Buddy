import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/post.dart';

/// A post by its id, for whoever came by its address.
final postProvider = FutureProvider.autoDispose.family<SocialPost, String>((ref, id) {
  ref.watch(accountIdProvider);
  return ref.watch(tootiServiceProvider).fetchPost(id);
});
