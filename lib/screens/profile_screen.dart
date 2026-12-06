import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/local_profile.dart';
import '../services/profile_service.dart';
import '../services/supabase_service.dart';
import '../widgets/online_sync_banner.dart';
import '../widgets/profile_avatar.dart';
import 'app_settings_screen.dart';
import 'auth_screen.dart';
import 'edit_profile_screen.dart';
import 'help_support_screen.dart';
import 'my_list_screen.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final ProfileService _profileService = ProfileService();

  @override
  void initState() {
    super.initState();
    _profileService.loadProfile();
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.backgroundSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Sign Out?',
          style: TextStyle(color: Colors.white),
        ),
        content: const Text(
          'You will switch back to Guest Mode. Your local watch history on this device will remain available.',
          style: TextStyle(color: AppTheme.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text(
              'Cancel',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text(
              'Sign Out',
              style: TextStyle(
                color: AppTheme.primaryAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await SupabaseService.signOut();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Signed out. Now using Guest Mode.'),
        duration: Duration(seconds: 2),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: ValueListenableBuilder<LocalProfile>(
        valueListenable: ProfileService.notifier,
        builder: (context, profile, _) {
          return ValueListenableBuilder<AuthSnapshot>(
            valueListenable: SupabaseService.authNotifier,
            builder: (context, auth, _) {
              return ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  // Profile Header
                  Center(
                    child: Column(
                      children: [
                        GestureDetector(
                          onTap: () => _openEditProfile(context),
                          child: Stack(
                            children: [
                              ProfileAvatar(profile: profile, radius: 50),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: Container(
                                  width: 30,
                                  height: 30,
                                  decoration: BoxDecoration(
                                    color: AppTheme.primaryAccent,
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: AppTheme.backgroundMain,
                                      width: 2.5,
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.edit_rounded,
                                    size: 15,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 16),
                        Text(
                          profile.name,
                          style: Theme.of(context).textTheme.headlineMedium,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          auth.isSignedIn
                              ? '${auth.email ?? 'Signed In'} • Cloud Sync On'
                              : 'Guest Mode • Local history on this device',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),

                  // Online / Cloud Sync Status Banner
                  const OnlineSyncBanner(),
                  const SizedBox(height: 20),

                  // Account Action Tile
                  if (!auth.isSignedIn)
                    _buildListTile(
                      context,
                      Icons.login_rounded,
                      'Sign In / Create Account',
                      onTap: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (_) => const AuthScreen(),
                          ),
                        );
                      },
                    )
                  else
                    _buildListTile(
                      context,
                      Icons.logout_rounded,
                      'Sign Out',
                      onTap: _confirmSignOut,
                    ),

                  // Settings List
                  _buildListTile(
                    context,
                    Icons.edit_rounded,
                    'Edit Profile',
                    onTap: () => _openEditProfile(context),
                  ),
                  _buildListTile(
                    context,
                    Icons.bookmark_rounded,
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
                  _buildListTile(
                    context,
                    Icons.settings_rounded,
                    'App Settings',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const AppSettingsScreen(),
                        ),
                      );
                    },
                  ),
                  _buildListTile(
                    context,
                    Icons.help_outline_rounded,
                    'Help & Support',
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (context) => const HelpSupportScreen(),
                        ),
                      );
                    },
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  void _openEditProfile(BuildContext context) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => const EditProfileScreen(),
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
