import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../services/app_settings_service.dart';
import '../services/my_list_service.dart';
import '../services/stream_server.dart';
import '../services/supabase_service.dart';
import '../services/watch_history_service.dart';
import '../widgets/online_sync_banner.dart';
import '../widgets/shimmer_loading.dart';
import 'auth_screen.dart';

class AppSettingsScreen extends StatefulWidget {
  const AppSettingsScreen({super.key});

  @override
  State<AppSettingsScreen> createState() => _AppSettingsScreenState();
}

class _AppSettingsScreenState extends State<AppSettingsScreen> {
  final AppSettingsService _settingsService = AppSettingsService();
  final MyListService _myListService = MyListService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();

  AppSettings _settings = AppSettings.defaults;
  StreamServer _preferredServer = StreamServer.values.first;
  int _myListCount = 0;
  int _historyCount = 0;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    WatchHistoryService.revisionNotifier.addListener(_loadAll);
    MyListService.revisionNotifier.addListener(_loadAll);
    _loadAll();
  }

  @override
  void dispose() {
    WatchHistoryService.revisionNotifier.removeListener(_loadAll);
    MyListService.revisionNotifier.removeListener(_loadAll);
    super.dispose();
  }

  Future<void> _loadAll() async {
    final results = await Future.wait([
      _settingsService.loadSettings(),
      StreamServer.loadPreferred(),
      _myListService.getMyList(),
      _watchHistoryService.getWatchHistory(),
    ]);
    if (!mounted) return;
    setState(() {
      _settings = results[0] as AppSettings;
      _preferredServer = results[1] as StreamServer;
      _myListCount = (results[2] as List).length;
      _historyCount = (results[3] as List).length;
      _loading = false;
    });
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await _settingsService.saveSettings(updated);
  }

  Future<void> _setServer(StreamServer server) async {
    await server.savePreferred();
    if (!mounted) return;
    setState(() => _preferredServer = server);
    _showSnack('Default stream server set to ${server.label}');
  }

  Future<void> _confirmAndClearHistory() async {
    final isSignedIn = SupabaseService.currentAuth.isSignedIn;
    final itemLabel = _historyCount == 1 ? 'item' : 'items';
    final confirmed = await _showConfirmDialog(
      title: 'Clear Watch History?',
      message: isSignedIn
          ? 'This permanently removes all $_historyCount watched $itemLabel from this device and your synced cloud account.'
          : 'This removes all $_historyCount watched $itemLabel stored locally on this device.',
      confirmLabel: 'Clear History',
    );
    if (!confirmed) return;

    await _watchHistoryService.clearHistory();
    await _loadAll();
    if (!mounted) return;
    _showSnack('Watch history cleared');
  }

  Future<void> _confirmSignOut() async {
    final confirmed = await _showConfirmDialog(
      title: 'Sign Out?',
      message:
          'You will switch back to Guest Mode. Your local watch history on this device will remain available.',
      confirmLabel: 'Sign Out',
    );
    if (!confirmed) return;

    await SupabaseService.signOut();
    if (!mounted) return;
    _showSnack('Signed out. Using Guest Mode.');
  }

  Future<void> _confirmAndClearMyList() async {
    final confirmed = await _showConfirmDialog(
      title: 'Clear My List?',
      message:
          'This removes all $_myListCount saved titles from your local My List.',
      confirmLabel: 'Clear List',
    );
    if (!confirmed) return;

    await _myListService.clearList();
    await _loadAll();
    if (!mounted) return;
    _showSnack('My List cleared');
  }

  Future<void> _confirmAndResetSettings() async {
    final confirmed = await _showConfirmDialog(
      title: 'Reset App Settings?',
      message:
          'All playback and preference toggles will be restored to their local defaults.',
      confirmLabel: 'Reset Settings',
    );
    if (!confirmed) return;

    await _settingsService.resetSettings();
    await StreamServer.values.first.savePreferred();
    await _loadAll();
    if (!mounted) return;
    _showSnack('App settings restored to defaults');
  }

  Future<bool> _showConfirmDialog({
    required String title,
    required String message,
    required String confirmLabel,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppTheme.backgroundSecondary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: Text(title, style: const TextStyle(color: Colors.white)),
        content: Text(
          message,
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
            child: Text(
              confirmLabel,
              style: const TextStyle(
                color: AppTheme.primaryAccent,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
    return result ?? false;
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        duration: const Duration(seconds: 2),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('App Settings')),
      body: _loading
          ? const SettingsShimmer()
          : SingleChildScrollView(
              padding: const EdgeInsets.all(20),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 720),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const OnlineSyncBanner(),
                      const SizedBox(height: 24),

                      // Account & Cloud Sync Section
                      ValueListenableBuilder<AuthSnapshot>(
                        valueListenable: SupabaseService.authNotifier,
                        builder: (context, auth, _) {
                          return _SectionCard(
                            title: 'Online Account & Cloud Sync',
                            icon: Icons.cloud_sync_rounded,
                            children: [
                              if (!auth.isSignedIn) ...[
                                ListTile(
                                  leading: const Icon(
                                    Icons.login_rounded,
                                    color: AppTheme.primaryAccent,
                                  ),
                                  title: const Text(
                                    'Sign In or Create Account',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: const Text(
                                    'Optional — automatically sync watch history between mobile and PC via Supabase',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  trailing: const Icon(
                                    Icons.chevron_right,
                                    color: AppTheme.textSecondary,
                                  ),
                                  onTap: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const AuthScreen(),
                                      ),
                                    );
                                  },
                                ),
                              ] else ...[
                                ListTile(
                                  leading: const Icon(
                                    Icons.cloud_done_rounded,
                                    color: Color(0xFF26A69A),
                                  ),
                                  title: Text(
                                    auth.email ?? 'Signed In Account',
                                    style: const TextStyle(color: Colors.white),
                                  ),
                                  subtitle: Text(
                                    auth.isSyncing
                                        ? 'Syncing watch history with Supabase...'
                                        : (auth.lastSyncError ??
                                            'Watch history syncs automatically across mobile and PC'),
                                    style: const TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  trailing: TextButton(
                                    onPressed: auth.isSyncing
                                        ? null
                                        : () async {
                                            final ok =
                                                await SupabaseService.syncNow();
                                            if (!mounted) return;
                                            _showSnack(
                                              ok
                                                  ? 'Watch history synced with cloud'
                                                  : 'Unable to sync right now',
                                            );
                                          },
                                    child: Text(
                                      auth.isSyncing ? 'Syncing...' : 'Sync Now',
                                    ),
                                  ),
                                ),
                                const Divider(
                                  height: 1,
                                  color: Colors.white10,
                                ),
                                ListTile(
                                  leading: const Icon(
                                    Icons.logout_rounded,
                                    color: AppTheme.textSecondary,
                                  ),
                                  title: const Text(
                                    'Sign Out',
                                    style: TextStyle(color: Colors.white),
                                  ),
                                  subtitle: const Text(
                                    'Switch back to Guest Mode (keeps local history on this device)',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                  trailing: TextButton(
                                    onPressed: _confirmSignOut,
                                    child: const Text('Sign Out'),
                                  ),
                                ),
                              ],
                            ],
                          );
                        },
                      ),

                      const SizedBox(height: 20),

                      // Playback & Streaming Section
                      _SectionCard(
                        title: 'Playback & Streaming',
                        icon: Icons.play_circle_outline_rounded,
                        children: [
                          Padding(
                            padding: const EdgeInsets.fromLTRB(16, 4, 16, 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Default Stream Server',
                                  style: Theme.of(context).textTheme.bodyLarge,
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Choose the preferred server used when opening titles.',
                                  style: Theme.of(context).textTheme.bodySmall,
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 8,
                                  children: [
                                    for (final server in StreamServer.values)
                                      ChoiceChip(
                                        label: Text(server.label),
                                        selected: _preferredServer == server,
                                        selectedColor: AppTheme.primaryAccent,
                                        backgroundColor:
                                            AppTheme.backgroundMain,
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
                          const Divider(height: 1, color: Colors.white10),
                          SwitchListTile(
                            value: _settings.autoPlayNext,
                            activeThumbColor: AppTheme.primaryAccent,
                            title: const Text(
                              'Autoplay Next Episode',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: const Text(
                              'Automatically advance to the next episode when supported',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            onChanged: (value) => _updateSettings(
                              _settings.copyWith(autoPlayNext: value),
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          SwitchListTile(
                            value: _settings.dataSaver,
                            activeThumbColor: AppTheme.primaryAccent,
                            title: const Text(
                              'Data Saver Mode',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: const Text(
                              'Prefer lighter thumbnails and reduced background loading',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            onChanged: (value) => _updateSettings(
                              _settings.copyWith(dataSaver: value),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Privacy & Preferences Section
                      _SectionCard(
                        title: 'Privacy & Preferences',
                        icon: Icons.lock_outline_rounded,
                        children: [
                          SwitchListTile(
                            value: _settings.saveWatchHistory,
                            activeThumbColor: AppTheme.primaryAccent,
                            title: const Text(
                              'Save Local Watch History',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: const Text(
                              'Keep a private on-device list of titles you have watched',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            onChanged: (value) => _updateSettings(
                              _settings.copyWith(saveWatchHistory: value),
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          SwitchListTile(
                            value: _settings.showKeyboardHints,
                            activeThumbColor: AppTheme.primaryAccent,
                            title: const Text(
                              'Show Shortcut Hints',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: const Text(
                              'Display helpful navigation shortcut badges on desktop',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            onChanged: (value) => _updateSettings(
                              _settings.copyWith(showKeyboardHints: value),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // Local Storage Section
                      _SectionCard(
                        title: 'On-Device Storage',
                        icon: Icons.storage_rounded,
                        children: [
                          ListTile(
                            leading: const Icon(
                              Icons.history_rounded,
                              color: AppTheme.textSecondary,
                            ),
                            title: const Text(
                              'Clear Watch History',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: ValueListenableBuilder<AuthSnapshot>(
                              valueListenable: SupabaseService.authNotifier,
                              builder: (context, auth, _) {
                                final itemLabel =
                                    _historyCount == 1 ? 'item' : 'items';
                                return Text(
                                  auth.isSignedIn
                                      ? '$_historyCount $itemLabel synced across your devices'
                                      : '$_historyCount local $itemLabel saved on this device',
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12.5,
                                  ),
                                );
                              },
                            ),
                            trailing: TextButton(
                              onPressed: _historyCount > 0
                                  ? _confirmAndClearHistory
                                  : null,
                              child: const Text('Clear'),
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          ListTile(
                            leading: const Icon(
                              Icons.bookmark_remove_outlined,
                              color: AppTheme.textSecondary,
                            ),
                            title: const Text(
                              'Clear My List',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: Text(
                              '$_myListCount local ${_myListCount == 1 ? 'title' : 'titles'} bookmarked on this device',
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: _myListCount > 0
                                  ? _confirmAndClearMyList
                                  : null,
                              child: const Text('Clear'),
                            ),
                          ),
                          const Divider(height: 1, color: Colors.white10),
                          ListTile(
                            leading: const Icon(
                              Icons.restore_rounded,
                              color: AppTheme.textSecondary,
                            ),
                            title: const Text(
                              'Reset App Settings',
                              style: TextStyle(color: Colors.white),
                            ),
                            subtitle: const Text(
                              'Restore all toggles and stream server to default',
                              style: TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 12.5,
                              ),
                            ),
                            trailing: TextButton(
                              onPressed: _confirmAndResetSettings,
                              child: const Text('Reset'),
                            ),
                          ),
                        ],
                      ),

                      const SizedBox(height: 20),

                      // About & Safety Footer
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          color: AppTheme.backgroundSecondary,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.check_circle_outline_rounded,
                              color: Color(0xFF26A69A),
                              size: 24,
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    'Watchly • Version 1.0.0',
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodyLarge
                                        ?.copyWith(fontWeight: FontWeight.w600),
                                  ),
                                  const SizedBox(height: 2),
                                  const Text(
                                    'Online Edition • Optional Supabase Cloud Sync & Guest Mode',
                                    style: TextStyle(
                                      color: AppTheme.textSecondary,
                                      fontSize: 12.5,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 16),
                    ],
                  ),
                ),
              ),
            ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final List<Widget> children;

  const _SectionCard({
    required this.title,
    required this.icon,
    required this.children,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.backgroundSecondary,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 10),
            child: Row(
              children: [
                Icon(icon, color: AppTheme.primaryAccent, size: 20),
                const SizedBox(width: 10),
                Text(
                  title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ],
            ),
          ),
          ...children,
          const SizedBox(height: 6),
        ],
      ),
    );
  }
}
