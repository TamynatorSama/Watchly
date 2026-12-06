import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../screens/auth_screen.dart';
import '../services/supabase_service.dart';

/// Auth-aware banner that clearly communicates Watchly's online cloud-sync
/// capabilities (and lets guests sign in with one tap).
class OnlineSyncBanner extends StatelessWidget {
  final VoidCallback? onOpenAuth;

  const OnlineSyncBanner({super.key, this.onOpenAuth});

  void _handleOpenAuth(BuildContext context) {
    if (onOpenAuth != null) {
      onOpenAuth!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const AuthScreen()),
    );
  }

  Future<void> _handleSyncNow(BuildContext context) async {
    final messenger = ScaffoldMessenger.of(context);
    final ok = await SupabaseService.syncNow();
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Watch history synced with cloud'
              : 'Unable to sync right now. Check your connection.',
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
  }

  String _formatLastSynced(DateTime timestamp) {
    final diff = DateTime.now().difference(timestamp);
    if (diff.inSeconds < 45) return 'Synced just now';
    if (diff.inMinutes < 60) return 'Synced ${diff.inMinutes}m ago';
    if (diff.inHours < 24) return 'Synced ${diff.inHours}h ago';
    return 'Synced ${diff.inDays}d ago';
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<AuthSnapshot>(
      valueListenable: SupabaseService.authNotifier,
      builder: (context, auth, _) {
        final isSignedIn = auth.isSignedIn;
        final hasError = isSignedIn && auth.lastSyncError != null;
        final accentColor = hasError
            ? const Color(0xFFFFB300)
            : (isSignedIn ? const Color(0xFF26A69A) : AppTheme.primaryAccent);

        final title = isSignedIn
            ? (hasError ? 'Cloud Sync Needs Attention' : 'Online Cloud Sync Active')
            : 'Online Version • Cloud Sync Available';

        String subtitle;
        if (!isSignedIn) {
          subtitle =
              'You are using Guest Mode with local watch history. Sign in or create an account anytime to automatically merge and sync your history across mobile and PC.';
        } else if (auth.isSyncing) {
          subtitle = 'Syncing your watch history with Supabase...';
        } else if (hasError) {
          subtitle = auth.lastSyncError!;
        } else {
          final syncedSuffix = auth.lastSyncedAt != null
              ? ' • ${_formatLastSynced(auth.lastSyncedAt!)}'
              : '';
          subtitle =
              'Signed in as ${auth.email ?? 'your account'}$syncedSuffix. Watch history syncs automatically between mobile and PC.';
        }

        return Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                accentColor.withValues(alpha: 0.2),
                AppTheme.backgroundSecondary,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: accentColor.withValues(alpha: 0.4),
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: accentColor.withValues(alpha: 0.2),
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Icon(
                  hasError
                      ? Icons.cloud_off_rounded
                      : (isSignedIn
                          ? Icons.cloud_done_rounded
                          : Icons.cloud_sync_rounded),
                  color: accentColor,
                  size: 21,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontSize: 14.5,
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                            height: 1.45,
                          ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 8,
                      children: [
                        if (!isSignedIn)
                          ElevatedButton.icon(
                            onPressed: () => _handleOpenAuth(context),
                            icon: const Icon(Icons.login_rounded, size: 16),
                            label: const Text('Sign In / Sign Up'),
                            style: ElevatedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          )
                        else
                          OutlinedButton.icon(
                            onPressed: auth.isSyncing
                                ? null
                                : () => _handleSyncNow(context),
                            icon: auth.isSyncing
                                ? const SizedBox(
                                    width: 14,
                                    height: 14,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.white70,
                                    ),
                                  )
                                : const Icon(Icons.sync_rounded, size: 16),
                            label: Text(
                              auth.isSyncing
                                  ? 'Syncing...'
                                  : (hasError ? 'Retry Sync' : 'Sync Now'),
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              side: BorderSide(
                                color: accentColor.withValues(alpha: 0.6),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 14,
                                vertical: 8,
                              ),
                              textStyle: const TextStyle(
                                fontSize: 12.5,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
