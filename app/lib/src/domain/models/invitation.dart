import '../../core/l10n/l10n.dart';

/// Someone asks the person into a space.
class Invitation {
  const Invitation({required this.id, this.space = '', this.picture = '', this.from = '', this.at});

  factory Invitation.fromJson(Map<String, dynamic> j) {
    String of(Object? map, String key) => map is Map ? '${map[key] ?? ''}' : '';
    String first(String a, String b) => a.isNotEmpty ? a : b;
    return Invitation(
      id: of(j, 'id'),
      space: first(of(j['space'], 'name'), of(j, 'space_name')),
      picture: of(j, 'space_avatar'),
      from: first(of(j, 'inviter_handle'), of(j['inviter'], 'handle')),
      at: DateTime.tryParse(of(j, 'created_at')),
    );
  }

  final String id;
  final String space;

  /// The space's picture (a stored file's id), "" when it has none.
  final String picture;

  /// The handle of who asks.
  final String from;
  final DateTime? at;

  String get spaceName => space.isEmpty ? appL10n.project : space;
}
