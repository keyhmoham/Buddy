import 'dart:async';

typedef AdminAction =
    Future<void> Function(
      String namespace,
      String action,
      Map<String, dynamic> initialBody,
    );

typedef AdminDirectAction =
    Future<dynamic> Function(
      String namespace,
      String action,
      Map<String, dynamic> body,
    );

/// Reads backend data a form needs to offer choices (providers, categories).
typedef AdminLookup = Future<dynamic> Function(
    String namespace, String action, Map<String, dynamic> body);

/// Keys in an initial body that only describe the target to the form (its
/// display name, current figures). They are never sent to the backend.
const _contextKeys = {'_name', '_cap', '_spent', '_amount', '_kind', '_cost'};

Map<String, dynamic> clean(Map<String, dynamic> body) => {
      for (final e in body.entries)
        if (!_contextKeys.contains(e.key)) e.key: e.value
    };
