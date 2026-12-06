import 'package:flutter/material.dart';
import '../../core/theme.dart';
import '../../models/local_profile.dart';
import '../../screens/app_settings_screen.dart';
import '../../screens/auth_screen.dart';
import '../../screens/edit_profile_screen.dart';
import '../../screens/help_support_screen.dart';
import '../../services/my_list_service.dart';
import '../../services/profile_service.dart';
import '../../services/stream_server.dart';
import '../../services/supabase_service.dart';
import '../../services/watch_history_service.dart';
import '../../widgets/online_sync_banner.dart';
import '../../widgets/profile_avatar.dart';
import 'pc_my_list_screen.dart';

class PcProfileScreen extends StatefulWidget {
  final ValueNotifier<int>? activeTabNotifier;
  final int tabIndex;
  final VoidCallback? onOpenMyList;

  const PcProfileScreen({
    super.key,
    this.activeTabNotifier,
    this.tabIndex = 5,
    this.onOpenMyList,
  });

  @override
  State<PcProfileScreen> createState() => _PcProfileScreenState();
}

class _PcProfileScreenState extends State<PcProfileScreen> {
  final MyListService _myListService = MyListService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();
  final ProfileService _profileService = ProfileService();

  int _myListCount = 0;
  int _historyCount = 0;
  StreamServer _preferredServer = StreamServer.values.first;

  @override
  void initState() {
    super.initState();
    widget.activeTabNotifier?.addListener(_onTabChanged);
    WatchHistoryService.revisionNotifier.addListener(_loadStats);
    MyListService.revisionNotifier.addListener(_loadStats);
    _loadStats();
  }

  @override
  void dispose() {
    widget.activeTabNotifier?.removeListener(_onTabChanged);
    WatchHistoryService.revisionNotifier.removeListener(_loadStats);
    MyListService.revisionNotifier.removeListener(_loadStats);
    super.dispose();
  }

  void _onTabChanged() {
    if (widget.activeTabNotifier?.value == widget.tabIndex) {
      _loadStats();
    }
  }

  Future<void> _loadStats() async {
    final results = await Future.wait([
      _myListService.getMyList(),
      _watchHistoryService.getWatchHistory(),
      StreamServer.loadPreferred(),
      _profileService.loadProfile(),
    ]);
    if (!mounted) return;
    setState(() {
      _myListCount = (results[0] as List).length;
      _historyCount = (results[1] as List).length;
      _preferredServer = results[2] as StreamServer;
    });
  }

  Future<void> _setServer(StreamServer server) async {
    await server.savePreferred();
    if (!mounted) return;
    setState(() => _preferredServer = server);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Default stream server set to ${server.label}'),
        duration: const Duration(seconds: 1),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
  }

  Future<void> _clearHistory() async {
    final isSignedIn = SupabaseService.currentAuth.isSignedIn;
    final itemLabel = _historyCount == 1 ? 'item' : 'items';
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.backgroundSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text(
          'Clear Watch History?',
          style: TextStyle(color: Colors.white),
        ),
        content: Text(
          isSignedIn
              ? 'This will permanently remove all $_historyCount watched $itemLabel from this device and your synced cloud account.'
              : 'This will permanently remove all $_historyCount watched $itemLabel stored locally on this device.',
          style: const TextStyle(color: AppTheme.textSecondary),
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
              'Clear History',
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

    await _watchHistoryService.clearHistory();
    await _loadStats();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Watch history cleared'),
        duration: Duration(seconds: 1),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.backgroundSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Sign Out?', style: TextStyle(color: Colors.white)),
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
    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(36, 28, 36, 40),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Profile & Settings',
            style: Theme.of(
              context,
            ).textTheme.displaySmall?.copyWith(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 6),
          Text(
            'Manage your account, cloud watch-history sync, playback server, and desktop preferences.',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 20),

          const OnlineSyncBanner(),
          const SizedBox(height: 24),

          // Two-column desktop layout
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Left Profile Summary Card
              SizedBox(
                width: 320,
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundSecondary,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: ValueListenableBuilder<LocalProfile>(
                    valueListenable: ProfileService.notifier,
                    builder: (context, profile, _) {
                      return ValueListenableBuilder<AuthSnapshot>(
                        valueListenable: SupabaseService.authNotifier,
                        builder: (context, auth, _) {
                          return Column(
                            children: [
                              ProfileAvatar(profile: profile, radius: 48),
                              const SizedBox(height: 16),
                              Text(
                                profile.name,
                                style: Theme.of(
                                  context,
                                ).textTheme.headlineMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 4),
                              Text(
                                auth.isSignedIn
                                    ? (auth.email ?? 'Cloud Sync Active')
                                    : 'Guest Mode • Local history',
                                style: Theme.of(context).textTheme.bodyMedium,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              const SizedBox(height: 24),

                              // Stats Row
                              Row(
                                children: [
                                  Expanded(
                                    child: _StatBox(
                                      label: 'My List',
                                      value: '$_myListCount',
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: _StatBox(
                                      label: 'Watched',
                                      value: '$_historyCount',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 20),

                              SizedBox(
                                width: double.infinity,
                                child: ElevatedButton.icon(
                                  onPressed: () {
                                    if (widget.onOpenMyList != null) {
                                      widget.onOpenMyList!();
                                    } else {
                                      Navigator.push(
                                        context,
                                        MaterialPageRoute(
                                          builder: (_) =>
                                              const PcMyListScreen(),
                                        ),
                                      ).then((_) => _loadStats());
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.bookmark_rounded,
                                    size: 18,
                                  ),
                                  label: const Text('Open My List'),
                                  style: ElevatedButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 14,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              SizedBox(
                                width: double.infinity,
                                child: OutlinedButton.icon(
                                  onPressed: auth.isSignedIn
                                      ? _confirmSignOut
                                      : () {
                                          Navigator.push(
                                            context,
                                            MaterialPageRoute(
                                              builder: (_) =>
                                                  const AuthScreen(),
                                            ),
                                          );
                                        },
                                  icon: Icon(
                                    auth.isSignedIn
                                        ? Icons.logout_rounded
                                        : Icons.login_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    auth.isSignedIn
                                        ? 'Sign Out'
                                        : 'Sign In / Sign Up',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: Colors.white,
                                    side: BorderSide(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                    ),
                                    padding: const EdgeInsets.symmetric(
                                      vertical: 13,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          );
                        },
                      );
                    },
                  ),
                ),
              ),

              const SizedBox(width: 28),

              // Right Settings Cards
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Playback Server Card
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundSecondary,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.dns_rounded,
                                color: AppTheme.primaryAccent,
                                size: 22,
                              ),
                              const SizedBox(width: 10),
                              Text(
                                'Default Stream Server',
                                style: Theme.of(context).textTheme.titleLarge,
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(
                            'Choose the default streaming provider used when launching movies and shows.',
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                          const SizedBox(height: 16),
                          Wrap(
                            spacing: 12,
                            children: [
                              for (final server in StreamServer.values)
                                ChoiceChip(
                                  label: Text(server.label),
                                  selected: _preferredServer == server,
                                  selectedColor: AppTheme.primaryAccent,
                                  backgroundColor: AppTheme.backgroundMain,
                                  labelStyle: TextStyle(
                                    color: _preferredServer == server
                                        ? Colors.white
                                        : AppTheme.textSecondary,
                                    fontWeight: FontWeight.w600,
                                  ),
                                  onSelected: (_) => _setServer(server),
                                ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    const SizedBox(height: 20),

                    // Settings Grid
                    Wrap(
                      spacing: 16,
                      runSpacing: 16,
                      children: [
                        _SettingsCard(
                          icon: Icons.edit_rounded,
                          title: 'Edit Profile',
                          subtitle: 'Update local display name and avatar',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const EditProfileScreen(),
                              ),
                            );
                          },
                        ),
                        _SettingsCard(
                          icon: Icons.history_rounded,
                          title: 'Clear Watch History',
                          subtitle:
                              'Remove all $_historyCount watched ${_historyCount == 1 ? 'item' : 'items'}',
                          onTap: _historyCount > 0 ? _clearHistory : null,
                        ),
                        _SettingsCard(
                          icon: Icons.settings_rounded,
                          title: 'App Settings',
                          subtitle: 'Cloud sync, playback & storage',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const AppSettingsScreen(),
                              ),
                            ).then((_) => _loadStats());
                          },
                        ),
                        _SettingsCard(
                          icon: Icons.help_outline_rounded,
                          title: 'Help & Support',
                          subtitle: 'Cloud sync info, FAQ & shortcuts',
                          onTap: () {
                            Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => const HelpSupportScreen(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StatBox extends StatelessWidget {
  final String label;
  final String value;

  const _StatBox({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: BoxDecoration(
        color: AppTheme.backgroundMain,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            style: const TextStyle(color: AppTheme.textSecondary, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SettingsCard extends StatefulWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback? onTap;

  const _SettingsCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    this.onTap,
  });

  @override
  State<_SettingsCard> createState() => _SettingsCardState();
}

class _SettingsCardState extends State<_SettingsCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: widget.onTap != null
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 280,
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: AppTheme.backgroundSecondary,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: _hovered && widget.onTap != null
                  ? AppTheme.primaryAccent.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.07),
            ),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: AppTheme.primaryAccent.withValues(alpha: 0.14),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  widget.icon,
                  color: AppTheme.primaryAccent,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      widget.title,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 14.5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      widget.subtitle,
                      style: const TextStyle(
                        color: AppTheme.textSecondary,
                        fontSize: 12,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
