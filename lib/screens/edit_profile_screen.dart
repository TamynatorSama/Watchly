import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../models/local_profile.dart';
import '../services/profile_service.dart';
import '../services/supabase_service.dart';
import '../widgets/local_only_banner.dart';
import '../widgets/profile_avatar.dart';

class EditProfileScreen extends StatefulWidget {
  const EditProfileScreen({super.key});

  @override
  State<EditProfileScreen> createState() => _EditProfileScreenState();
}

class _EditProfileScreenState extends State<EditProfileScreen> {
  final ProfileService _profileService = ProfileService();
  late final TextEditingController _nameController;

  late String _selectedAvatarId;
  late int _selectedColorValue;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final current = ProfileService.current;
    _nameController = TextEditingController(text: current.name);
    _selectedAvatarId = current.avatarId;
    _selectedColorValue = current.colorValue;
    _loadLatest();
  }

  Future<void> _loadLatest() async {
    final loaded = await _profileService.loadProfile();
    if (!mounted) return;
    setState(() {
      _nameController.text = loaded.name;
      _selectedAvatarId = loaded.avatarId;
      _selectedColorValue = loaded.colorValue;
    });
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  LocalProfile get _previewProfile {
    final trimmed = _nameController.text.trim();
    return LocalProfile(
      name: trimmed.isEmpty ? LocalProfile.defaultName : trimmed,
      avatarId: _selectedAvatarId,
      colorValue: _selectedColorValue,
    );
  }

  Future<void> _save() async {
    if (_saving) return;
    setState(() => _saving = true);
    final saved = await _profileService.saveProfile(_previewProfile);
    if (SupabaseService.isSignedIn) {
      await SupabaseService.updateDisplayName(saved.name);
    }
    if (!mounted) return;
    setState(() => _saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          SupabaseService.isSignedIn
              ? 'Profile updated and display name synced'
              : 'Profile saved locally on this device',
        ),
        duration: const Duration(seconds: 2),
        backgroundColor: AppTheme.backgroundSecondary,
      ),
    );
    Navigator.of(context).pop(true);
  }

  Future<void> _resetToDefault() async {
    final defaults = LocalProfile.defaults;
    setState(() {
      _nameController.text = defaults.name;
      _selectedAvatarId = defaults.avatarId;
      _selectedColorValue = defaults.colorValue;
    });
  }

  @override
  Widget build(BuildContext context) {
    final preview = _previewProfile;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        actions: [
          TextButton(
            onPressed: _resetToDefault,
            child: const Text(
              'Reset',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          ),
          const SizedBox(width: 8),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueListenableBuilder<AuthSnapshot>(
                  valueListenable: SupabaseService.authNotifier,
                  builder: (context, auth, _) {
                    if (auth.isSignedIn) {
                      return const LocalOnlyBanner(
                        title: 'Account & Device Profile',
                        message:
                            'Your display name syncs with your Supabase account across devices. Your avatar icon and accent color are customized per device.',
                        icon: Icons.cloud_done_rounded,
                      );
                    }
                    return const LocalOnlyBanner(
                      title: 'Local Profile Only',
                      message:
                          'Your display name and avatar are stored only on this device. Nothing is synced or sent to any server.',
                      icon: Icons.smartphone_rounded,
                    );
                  },
                ),
                const SizedBox(height: 24),

                // Live Preview Card
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    vertical: 24,
                    horizontal: 20,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.backgroundSecondary,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.08),
                    ),
                  ),
                  child: Column(
                    children: [
                      ProfileAvatar(profile: preview, radius: 48),
                      const SizedBox(height: 14),
                      Text(
                        preview.name,
                        style: Theme.of(context).textTheme.headlineMedium,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Local Profile • Stored on this device',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // Display Name Input
                Text(
                  'Display Name',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _nameController,
                  maxLength: 32,
                  textInputAction: TextInputAction.done,
                  onChanged: (_) => setState(() {}),
                  style: const TextStyle(color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Enter your display name',
                    hintStyle: const TextStyle(color: AppTheme.textSecondary),
                    filled: true,
                    fillColor: AppTheme.backgroundSecondary,
                    counterStyle: const TextStyle(
                      color: AppTheme.textSecondary,
                    ),
                    prefixIcon: const Icon(
                      Icons.badge_outlined,
                      color: AppTheme.textSecondary,
                    ),
                    suffixIcon: _nameController.text.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear name',
                            icon: const Icon(
                              Icons.close_rounded,
                              color: AppTheme.textSecondary,
                              size: 20,
                            ),
                            onPressed: () {
                              _nameController.clear();
                              setState(() {});
                            },
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: BorderSide(
                        color: Colors.white.withValues(alpha: 0.08),
                      ),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                      borderSide: const BorderSide(
                        color: AppTheme.primaryAccent,
                        width: 1.5,
                      ),
                    ),
                  ),
                ),

                const SizedBox(height: 20),

                // Avatar Color Picker
                Text(
                  'Avatar Color',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: [
                    for (final option in AvatarColorOption.options)
                      _ColorSwatch(
                        color: option.color,
                        label: option.label,
                        selected:
                            _selectedColorValue == option.color.toARGB32(),
                        onTap: () => setState(
                          () => _selectedColorValue = option.color.toARGB32(),
                        ),
                      ),
                  ],
                ),

                const SizedBox(height: 28),

                // Avatar Icon Picker
                Text(
                  'Choose an Avatar',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 12),
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: AvatarPreset.presets.length,
                  gridDelegate: const SliverGridDelegateWithMaxCrossAxisExtent(
                    maxCrossAxisExtent: 112,
                    mainAxisSpacing: 12,
                    crossAxisSpacing: 12,
                    childAspectRatio: 1.0,
                  ),
                  itemBuilder: (context, index) {
                    final preset = AvatarPreset.presets[index];
                    final isSelected = preset.id == _selectedAvatarId;
                    final accent = Color(_selectedColorValue);

                    return InkWell(
                      onTap: () =>
                          setState(() => _selectedAvatarId = preset.id),
                      borderRadius: BorderRadius.circular(16),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? accent.withValues(alpha: 0.2)
                              : AppTheme.backgroundSecondary,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: isSelected
                                ? accent
                                : Colors.white.withValues(alpha: 0.08),
                            width: isSelected ? 2 : 1,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              preset.icon,
                              size: 30,
                              color: isSelected
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                            ),
                            const SizedBox(height: 6),
                            Text(
                              preset.label,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected
                                    ? FontWeight.w600
                                    : FontWeight.normal,
                                color: isSelected
                                    ? Colors.white
                                    : AppTheme.textSecondary,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),

                const SizedBox(height: 32),

                // Save Button
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _save,
                    icon: const Icon(Icons.check_rounded, size: 20),
                    label: Text(_saving ? 'Saving...' : 'Save Changes'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 16),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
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

class _ColorSwatch extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ColorSwatch({
    required this.color,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: label,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Colors.white : Colors.transparent,
              width: 2.5,
            ),
            boxShadow: selected
                ? [
                    BoxShadow(
                      color: color.withValues(alpha: 0.5),
                      blurRadius: 10,
                    ),
                  ]
                : null,
          ),
          child: selected
              ? const Icon(Icons.check_rounded, color: Colors.white, size: 20)
              : null,
        ),
      ),
    );
  }
}
