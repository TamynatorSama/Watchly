import 'package:flutter/material.dart';
import '../core/theme.dart';

class HelpSupportScreen extends StatelessWidget {
  const HelpSupportScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Help & Support')),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 720),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Online Sync & Guest Mode Hero Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFF26A69A).withValues(alpha: 0.22),
                        AppTheme.primaryAccent.withValues(alpha: 0.16),
                        AppTheme.backgroundSecondary,
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFF26A69A).withValues(alpha: 0.4),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              color: const Color(
                                0xFF26A69A,
                              ).withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Icon(
                              Icons.cloud_sync_rounded,
                              color: Color(0xFF4DB6AC),
                              size: 24,
                            ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Seamless Cloud Sync & Guest Mode',
                                  style: Theme.of(context)
                                      .textTheme
                                      .headlineSmall
                                      ?.copyWith(fontWeight: FontWeight.bold),
                                ),
                                const SizedBox(height: 2),
                                const Text(
                                  'Online Edition • Powered by Supabase',
                                  style: TextStyle(
                                    color: Color(0xFF80CBC4),
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),
                      Text(
                        'Watchly works both as a private local guest app and with optional Supabase cloud sync. Sign in to automatically merge and sync your watch history seamlessly between mobile and PC.',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Colors.white.withValues(alpha: 0.88),
                          height: 1.5,
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: [
                          _SafetyPill(
                            icon: Icons.devices_rounded,
                            label: 'Mobile & PC Sync',
                          ),
                          _SafetyPill(
                            icon: Icons.person_outline_rounded,
                            label: 'Optional Guest Mode',
                          ),
                          _SafetyPill(
                            icon: Icons.verified_user_outlined,
                            label: 'Safe & Private',
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 28),

                Text(
                  'Frequently Asked Questions',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),

                const _FaqCard(
                  question: 'Do I have to create an account to use Watchly?',
                  answer:
                      'No. You can use Watchly as a Guest at any time with your profile, My List, and watch history stored locally on your device. Creating an account is completely optional.',
                ),
                const SizedBox(height: 10),
                const _FaqCard(
                  question:
                      'What happens to my local watch history when I log in?',
                  answer:
                      'When you sign in to an existing account (or create a new one), Watchly automatically merges your device\'s local watch history with your Supabase cloud history—pushing anything watched on this device up to the cloud and pulling titles watched on your other devices.',
                ),
                const SizedBox(height: 10),
                const _FaqCard(
                  question: 'How does syncing between mobile and PC work?',
                  answer:
                      'While you are signed in, every movie or episode you watch, remove, or clear is synced automatically to Supabase. Opening Watchly on your other device refreshes your Continue Watching list automatically.',
                ),
                const SizedBox(height: 10),
                const _FaqCard(
                  question: 'What if a stream does not load or buffers?',
                  answer:
                      'Open App Settings and switch your Default Stream Server (for example between VidLink and Vidy), or switch servers directly inside the player.',
                ),
                const SizedBox(height: 10),
                const _FaqCard(
                  question: 'How do I clear my watch history or saved list?',
                  answer:
                      'Go to App Settings and use the On-Device Storage options to clear your Watch History (which also clears cloud history if you are signed in) or clear My List at any time.',
                ),

                const SizedBox(height: 28),

                // Desktop Keyboard Shortcuts Card
                Text(
                  'Desktop Keyboard Shortcuts',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundSecondary,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: const Column(
                    children: [
                      _ShortcutRow(keys: 'Ctrl + K', action: 'Quick Search'),
                      Divider(height: 20, color: Colors.white10),
                      _ShortcutRow(keys: 'Alt + 1', action: 'Go to Home'),
                      Divider(height: 20, color: Colors.white10),
                      _ShortcutRow(keys: 'Alt + 2', action: 'Go to Discover'),
                      Divider(height: 20, color: Colors.white10),
                      _ShortcutRow(keys: 'Alt + 3', action: 'Go to Search'),
                      Divider(height: 20, color: Colors.white10),
                      _ShortcutRow(keys: 'Alt + 4', action: 'Go to My List'),
                      Divider(height: 20, color: Colors.white10),
                      _ShortcutRow(
                        keys: 'Alt + 5',
                        action: 'Go to Profile & Settings',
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

class _SafetyPill extends StatelessWidget {
  final IconData icon;
  final String label;

  const _SafetyPill({required this.icon, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.07),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 15, color: const Color(0xFF80CBC4)),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _FaqCard extends StatelessWidget {
  final String question;
  final String answer;

  const _FaqCard({required this.question, required this.answer});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppTheme.backgroundSecondary,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
          iconColor: AppTheme.primaryAccent,
          collapsedIconColor: AppTheme.textSecondary,
          title: Text(
            question,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w600,
              fontSize: 14.5,
            ),
          ),
          children: [
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                answer,
                style: const TextStyle(
                  color: AppTheme.textSecondary,
                  fontSize: 13.5,
                  height: 1.5,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ShortcutRow extends StatelessWidget {
  final String keys;
  final String action;

  const _ShortcutRow({required this.keys, required this.action});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            action,
            style: const TextStyle(color: Colors.white, fontSize: 14),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
          decoration: BoxDecoration(
            color: AppTheme.backgroundMain,
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
          ),
          child: Text(
            keys,
            style: const TextStyle(
              color: AppTheme.textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
