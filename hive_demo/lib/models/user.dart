import 'package:hive/hive.dart';
part 'user.g.dart';

@HiveType(typeId: 0)
class User {
  @HiveField(0)
  final String id;

  @HiveField(1)
  String name;

  @HiveField(2)
  String email;

  @HiveField(3)
  int age;

  @HiveField(4)
  DateTime createdAt;

  @HiveField(5, defaultValue: [])
  List<String> tags;

  User({
    required this.id,
    required this.name,
    required this.email,
    required this.age,
    List<String>? tags,
  })  : createdAt = DateTime.now(),
        tags = tags ?? [];

  // Helper method to convert to Map
  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'name': name,
      'email': email,
      'age': age,
      'createdAt': createdAt.toIso8601String(),
      'tags': tags,
    };
  }

  // Helper method to create from Map
  factory User.fromMap(Map<String, dynamic> map) {
    return User(
      id: map['id'],
      name: map['name'],
      email: map['email'],
      age: map['age'],
      tags: List<String>.from(map['tags'] ?? []),
    );
  }
}
