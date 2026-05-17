import 'package:flutter/material.dart';
import 'package:hive_flutter/hive_flutter.dart';
import '../models/user.dart';
import '../services/user_service.dart';
import 'add_user_page.dart';
import 'edit_user_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final UserService _userService = UserService();
  final TextEditingController _searchController = TextEditingController();
  List<User> _filteredUsers = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadUsers();
    _searchController.addListener(_onSearchChanged);
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadUsers() async {
    setState(() => _isLoading = true);
    await Future.delayed(const Duration(milliseconds: 500)); // Simulate loading
    _filteredUsers = _userService.getAllUsers();
    setState(() => _isLoading = false);
  }

  void _onSearchChanged() {
    final query = _searchController.text.trim();
    if (query.isEmpty) {
      _filteredUsers = _userService.getAllUsers();
    } else {
      _filteredUsers = _userService.searchUsers(query);
    }
    setState(() {});
  }

  void _sortUsersByName() {
    _filteredUsers.sort((a, b) => a.name.compareTo(b.name));
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sorted by name')),
    );
  }

  void _sortUsersByDate() {
    _filteredUsers.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    setState(() {});
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Sorted by date')),
    );
  }

  void _showStatistics() {
    final stats = _userService.getStatistics();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('User Statistics'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Total Users: ${stats['count']}'),
            Text('Average Age: ${stats['averageAge']?.toStringAsFixed(1) ?? 0}'),
            if (stats['oldest'] != null)
              Text('Oldest: ${stats['oldest'].name} (${stats['oldest'].age})'),
            if (stats['youngest'] != null)
              Text('Youngest: ${stats['youngest'].name} (${stats['youngest'].age})'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('OK'),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(String userId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Delete'),
        content: const Text('Are you sure you want to delete this user?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () {
              _userService.deleteUser(userId);
              _loadUsers();
              Navigator.pop(context);
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('User deleted')),
              );
            },
            child: const Text('Delete', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Hive User Management'),
        actions: [
          IconButton(
            onPressed: _sortUsersByName,
            icon: const Icon(Icons.sort_by_alpha),
            tooltip: 'Sort by name',
          ),
          IconButton(
            onPressed: _sortUsersByDate,
            icon: const Icon(Icons.date_range),
            tooltip: 'Sort by date',
          ),
          IconButton(
            onPressed: _showStatistics,
            icon: const Icon(Icons.analytics),
            tooltip: 'Show statistics',
          ),
        ],
      ),
      body: Column(
        children: [
          // Search Bar
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search users...',
                prefixIcon: const Icon(Icons.search),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
                suffixIcon: IconButton(
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged();
                  },
                  icon: const Icon(Icons.clear),
                ),
              ),
            ),
          ),

          // User List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ValueListenableBuilder<Box<User>>(
                    valueListenable: Hive.box<User>('users').listenable(),
                    builder: (context, box, _) {
                      final users = _searchController.text.isEmpty
                          ? box.values.toList()
                          : _userService.searchUsers(_searchController.text);

                      if (users.isEmpty) {
                        return Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              const Icon(Icons.people,
                                  size: 64, color: Colors.grey),
                              const SizedBox(height: 16),
                              Text(
                                _searchController.text.isEmpty
                                    ? 'No users yet'
                                    : 'No users found',
                                style: const TextStyle(
                                  fontSize: 18,
                                  color: Colors.grey,
                                ),
                              ),
                            ],
                          ),
                        );
                      }

                      return ListView.builder(
                        itemCount: users.length,
                        itemBuilder: (context, index) {
                          final user = users[index];
                          return Card(
                            margin: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 4,
                            ),
                            child: ListTile(
                              leading: CircleAvatar(
                                backgroundColor: Colors.blue[100],
                                child: Text(
                                  user.name[0].toUpperCase(),
                                  style: const TextStyle(
                                    color: Colors.blue,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                              title: Text(
                                user.name,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(user.email),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      Chip(
                                        label: Text('Age: ${user.age}'),
                                        backgroundColor: Colors.blue[50],
                                      ),
                                      const SizedBox(width: 8),
                                      if (user.tags.isNotEmpty)
                                        Chip(
                                          label: Text(
                                            user.tags.length == 1
                                                ? user.tags.first
                                                : '${user.tags.length} tags',
                                          ),
                                          backgroundColor: Colors.green[50],
                                        ),
                                    ],
                                  ),
                                ],
                              ),
                              trailing: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  IconButton(
                                    onPressed: () {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (context) =>
                                              EditUserPage(user: user),
                                        ),
                                      ).then((_) => _loadUsers());
                                    },
                                    icon: const Icon(Icons.edit,
                                        color: Colors.blue),
                                    tooltip: 'Edit user',
                                  ),
                                  IconButton(
                                    onPressed: () => _confirmDelete(user.id),
                                    icon: const Icon(Icons.delete,
                                        color: Colors.red),
                                    tooltip: 'Delete user',
                                  ),
                                ],
                              ),
                              onTap: () {
                                // Show user details
                                showDialog(
                                  context: context,
                                  builder: (context) => AlertDialog(
                                    title: Text(user.name),
                                    content: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text('Email: ${user.email}'),
                                        Text('Age: ${user.age}'),
                                        Text(
                                            'Created: ${_formatDate(user.createdAt)}'),
                                        if (user.tags.isNotEmpty) ...[
                                          const SizedBox(height: 8),
                                          const Text('Tags:'),
                                          Wrap(
                                            spacing: 4,
                                            children: user.tags
                                                .map((tag) => Chip(
                                                      label: Text(tag),
                                                      labelStyle:
                                                          const TextStyle(
                                                              fontSize: 12),
                                                    ))
                                                .toList(),
                                          ),
                                        ],
                                      ],
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Navigator.pop(context),
                                        child: const Text('Close'),
                                      ),
                                    ],
                                  ),
                                );
                              },
                            ),
                          );
                        },
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => const AddUserPage(),
            ),
          ).then((_) => _loadUsers());
        },
        icon: const Icon(Icons.add),
        label: const Text('Add User'),
      ),
    );
  }

  String _formatDate(DateTime date) {
    return '${date.day}/${date.month}/${date.year} ${date.hour}:${date.minute.toString().padLeft(2, '0')}';
  }
}
