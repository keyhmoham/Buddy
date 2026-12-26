import '../models/elpian_node.dart';

/// A prop as a size: a finite, non-negative double, else null (Flutter
/// asserts on negative sizes and factors).
double? sizeProp(ElpianNode node, String key) {
  final v = numProp(node, key);
  return v == null || v < 0 || !v.isFinite ? null : v;
}

/// A prop as a double.
double? numProp(ElpianNode node, String key) {
  final v = node.props[key];
  if (v is num) return v.toDouble();
  if (v is String) return double.tryParse(v);
  return null;
}
