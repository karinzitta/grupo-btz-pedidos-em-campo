import 'package:field_orders/core/network/api_response.dart';

enum UserRole { admin, seller }

class AppUser {
  const AppUser({
    required this.uuid,
    required this.name,
    required this.email,
    required this.role,
  });

  factory AppUser.fromJson(Json json) => AppUser(
    uuid: json['uuid']! as String,
    name: json['name']! as String,
    email: json['email']! as String,
    role: UserRole.values.byName(json['type']! as String),
  );

  final String uuid;
  final String name;
  final String email;
  final UserRole role;

  String get displayName => name.trim().isEmpty ? email : name.trim();

  bool get isAdmin => role == UserRole.admin;

  Json toJson() => {
    'uuid': uuid,
    'name': name,
    'email': email,
    'type': role.name,
  };
}
