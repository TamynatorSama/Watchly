import 'package:flutter/material.dart';
import '../core/theme.dart';

/// Curated local-only avatar icons users can pick from without needing
/// external accounts or cloud uploads.
class AvatarPreset {
  final String id;
  final String label;
  final IconData icon;

  const AvatarPreset({
    required this.id,
    required this.label,
    required this.icon,
  });

  static const List<AvatarPreset> presets = [
    AvatarPreset(id: 'person', label: 'Classic', icon: Icons.person_rounded),
    AvatarPreset(
      id: 'movie',
      label: 'Cinema',
      icon: Icons.movie_filter_rounded,
    ),
    AvatarPreset(
      id: 'theaters',
      label: 'Popcorn',
      icon: Icons.theaters_rounded,
    ),
    AvatarPreset(id: 'tv', label: 'Series', icon: Icons.live_tv_rounded),
    AvatarPreset(id: 'star', label: 'Star', icon: Icons.star_rounded),
    AvatarPreset(
      id: 'rocket',
      label: 'Sci-Fi',
      icon: Icons.rocket_launch_rounded,
    ),
    AvatarPreset(
      id: 'gaming',
      label: 'Arcade',
      icon: Icons.sports_esports_rounded,
    ),
    AvatarPreset(
      id: 'music',
      label: 'Soundtrack',
      icon: Icons.music_note_rounded,
    ),
    AvatarPreset(id: 'pets', label: 'Companion', icon: Icons.pets_rounded),
    AvatarPreset(
      id: 'sparkles',
      label: 'Magic',
      icon: Icons.auto_awesome_rounded,
    ),
    AvatarPreset(
      id: 'headphones',
      label: 'Audio',
      icon: Icons.headphones_rounded,
    ),
    AvatarPreset(
      id: 'fire',
      label: 'Trending',
      icon: Icons.local_fire_department_rounded,
    ),
  ];

  static AvatarPreset byId(String id) {
    return presets.firstWhere(
      (preset) => preset.id == id,
      orElse: () => presets.first,
    );
  }
}

/// Curated accent colors for the local avatar background.
class AvatarColorOption {
  final String label;
  final Color color;

  const AvatarColorOption({required this.label, required this.color});

  static const List<AvatarColorOption> options = [
    AvatarColorOption(label: 'Purple', color: AppTheme.primaryAccent),
    AvatarColorOption(label: 'Indigo', color: Color(0xFF5C6BC0)),
    AvatarColorOption(label: 'Ocean', color: Color(0xFF29B6F6)),
    AvatarColorOption(label: 'Emerald', color: Color(0xFF26A69A)),
    AvatarColorOption(label: 'Amber', color: Color(0xFFFFB300)),
    AvatarColorOption(label: 'Coral', color: Color(0xFFFF7043)),
    AvatarColorOption(label: 'Crimson', color: Color(0xFFEF5350)),
    AvatarColorOption(label: 'Rose', color: Color(0xFFEC407A)),
  ];
}

/// User profile stored exclusively on this device.
class LocalProfile {
  static const String defaultName = 'Guest User';
  static const String defaultAvatarId = 'person';
  static final int defaultColorValue = AppTheme.primaryAccent.toARGB32();

  final String name;
  final String avatarId;
  final int colorValue;

  const LocalProfile({
    required this.name,
    required this.avatarId,
    required this.colorValue,
  });

  static LocalProfile get defaults => LocalProfile(
    name: defaultName,
    avatarId: defaultAvatarId,
    colorValue: defaultColorValue,
  );

  IconData get avatarIcon => AvatarPreset.byId(avatarId).icon;

  Color get avatarColor => Color(colorValue);

  LocalProfile copyWith({String? name, String? avatarId, int? colorValue}) {
    return LocalProfile(
      name: name ?? this.name,
      avatarId: avatarId ?? this.avatarId,
      colorValue: colorValue ?? this.colorValue,
    );
  }

  Map<String, dynamic> toJson() {
    return {'name': name, 'avatar_id': avatarId, 'color_value': colorValue};
  }

  factory LocalProfile.fromJson(Map<String, dynamic> json) {
    final rawName = (json['name'] as String?)?.trim() ?? '';
    final rawAvatarId = (json['avatar_id'] as String?) ?? defaultAvatarId;
    final rawColorValue = (json['color_value'] as int?) ?? defaultColorValue;

    return LocalProfile(
      name: rawName.isEmpty ? defaultName : rawName,
      avatarId: AvatarPreset.byId(rawAvatarId).id,
      colorValue: rawColorValue,
    );
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is LocalProfile &&
        other.name == name &&
        other.avatarId == avatarId &&
        other.colorValue == colorValue;
  }

  @override
  int get hashCode => Object.hash(name, avatarId, colorValue);
}
