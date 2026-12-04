import 'package:flutter/material.dart';
import '../core/theme.dart';
import 'my_list_screen.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Profile Header
          Center(
            child: Column(
              children: [
                const CircleAvatar(
                  radius: 50,
                  backgroundColor: AppTheme.backgroundSecondary,
                  child: Icon(Icons.person, size: 50, color: Colors.white),
                ),
                const SizedBox(height: 16),
                Text(
                  'Guest User',
                  style: Theme.of(context).textTheme.headlineMedium,
                ),
                Text(
                  'guest@streamly.com',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
            ),
          ),
          const SizedBox(height: 32),

          // Settings List
          _buildListTile(context, Icons.edit, 'Edit Profile'),
          _buildListTile(context, Icons.notifications, 'Notifications'),
          _buildListTile(
            context,
            Icons.bookmark,
            'My List',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => const MyListScreen(),
                ),
              );
            },
          ),
          const Divider(color: AppTheme.backgroundSecondary),
          _buildListTile(context, Icons.settings, 'App Settings'),
          _buildListTile(context, Icons.help, 'Help & Support'),
        ],
      ),
    );
  }

  Widget _buildListTile(
    BuildContext context,
    IconData icon,
    String title, {
    VoidCallback? onTap,
  }) {
    return ListTile(
      leading: Icon(icon, color: AppTheme.textSecondary),
      title: Text(title, style: Theme.of(context).textTheme.bodyLarge),
      trailing: const Icon(Icons.chevron_right, color: AppTheme.textSecondary),
      onTap: onTap ?? () {},
    );
  }
}
