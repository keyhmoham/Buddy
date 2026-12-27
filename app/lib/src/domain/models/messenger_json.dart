int messengerInt(Object? v) => v is num ? v.toInt() : int.tryParse('$v') ?? 0;

bool messengerBool(Object? v) => v == true;

String messengerStr(Object? v) => v is String ? v : (v == null ? '' : '$v');

List<T> messengerList<T>(Object? v, T Function(Map<String, dynamic>) f) => v is List
    ? [
        for (final e in v)
          if (e is Map) f(e.cast<String, dynamic>()),
      ]
    : <T>[];
