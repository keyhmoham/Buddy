import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers.dart';
import '../../../domain/models/uploaded_file.dart';

/// What the node knows of a file someone shared, by its id.
final uploadedFileProvider = FutureProvider.autoDispose.family<UploadedFile, String>(
  (ref, id) => ref.watch(buddyServiceProvider).fetchFile(id),
);
