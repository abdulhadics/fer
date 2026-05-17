import 'package:hive/hive.dart';
import '../models/user.dart';

class UserService {
  final Box<User> _userBox;

  UserService() : _userBox = Hive.box<User>('users');

  // CRUD Operations for Users
  Future<void> addUser(User user) async {
    await _userBox.put(user.id, user);
  }

  Future<void> updateUser(User user) async {
    await _userBox.put(user.id, user);
  }

  Future<void> deleteUser(String userId) async {
    await _userBox.delete(userId);
  }

  User? getUser(String userId) {
    return _userBox.get(userId);
  }

  List<User> getAllUsers() {
    return _userBox.values.toList();
  }

  List<User> searchUsers(String query) {
    return _userBox.values.where((user) {
      return user.name.toLowerCase().contains(query.toLowerCase()) ||
          user.email.toLowerCase().contains(query.toLowerCase());
    }).toList();
  }

  List<User> filterUsersByAge(int minAge, int maxAge) {
    return _userBox.values.where((user) {
      return user.age >= minAge && user.age <= maxAge;
    }).toList();
  }

  // Get users sorted by name
  List<User> getUsersSortedByName() {
    final users = _userBox.values.toList();
    users.sort((a, b) => a.name.compareTo(b.name));
    return users;
  }

  // Get users sorted by creation date
  List<User> getUsersSortedByDate() {
    final users = _userBox.values.toList();
    users.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return users;
  }

  // Get statistics
  Map<String, dynamic> getStatistics() {
    final users = _userBox.values.toList();
    if (users.isEmpty) {
      return {
        'count': 0,
        'averageAge': 0,
        'oldest': null,
        'youngest': null,
      };
    }

    final totalAge = users.fold(0, (sum, user) => sum + user.age);
    final averageAge = totalAge / users.length;

    users.sort((a, b) => a.age.compareTo(b.age));
    final youngest = users.first;
    final oldest = users.last;

    return {
      'count': users.length,
      'averageAge': averageAge,
      'oldest': oldest,
      'youngest': youngest,
    };
  }

  // Watch for changes
  Stream<List<User>> watchUsers() {
    return _userBox.watch().map((event) => getAllUsers());
  }
}
