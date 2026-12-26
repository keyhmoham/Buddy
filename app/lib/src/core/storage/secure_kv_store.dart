import 'dart:async';

/// Where a plugin's secrets live (secure storage), namespaced by the broker.
abstract class SecureKV {
  Future<String?> get(String key);
  Future<void> set(String key, String value);
  Future<void> del(String key);
}
