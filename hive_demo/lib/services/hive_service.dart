import 'package:hive/hive.dart';

class HiveService {
  // Singleton instance
  static final HiveService _instance = HiveService._internal();
  factory HiveService() => _instance;
  HiveService._internal();

  // Box names
  static const String userBox = 'users';
  static const String settingsBox = 'settings';

  // Initialize all boxes
  Future<void> init() async {
    // Boxes are already opened in main.dart
    // This method can be used for additional setup
  }

  // Generic methods for any box
  Future<void> addItem<T>(String boxName, String key, T value) async {
    final box = Hive.box<T>(boxName);
    await box.put(key, value);
  }

  Future<T?> getItem<T>(String boxName, String key) async {
    final box = Hive.box<T>(boxName);
    return box.get(key);
  }

  Future<void> updateItem<T>(String boxName, String key, T value) async {
    final box = Hive.box<T>(boxName);
    await box.put(key, value);
  }

  Future<void> deleteItem(String boxName, String key) async {
    final box = Hive.box(boxName);
    await box.delete(key);
  }

  Future<List<T>> getAllItems<T>(String boxName) async {
    final box = Hive.box<T>(boxName);
    return box.values.toList();
  }

  Future<void> clearBox(String boxName) async {
    final box = Hive.box(boxName);
    await box.clear();
  }

  // Watch for changes in a box
  Stream<BoxEvent> watchBox(String boxName) {
    final box = Hive.box(boxName);
    return box.watch();
  }
}
