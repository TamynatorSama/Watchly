class CastMember {
  final int id;
  final String name;
  final String? profilePath;
  final String character; // For cast
  final String department; // For crew
  final String job; // For crew (e.g., "Director")

  CastMember({
    required this.id,
    required this.name,
    this.profilePath,
    this.character = '',
    this.department = '',
    this.job = '',
  });

  factory CastMember.fromCastJson(Map<String, dynamic> json) {
    return CastMember(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'Unknown',
      profilePath: json['profile_path'],
      character: json['character'] ?? '',
    );
  }

  factory CastMember.fromCrewJson(Map<String, dynamic> json) {
    return CastMember(
      id: json['id'] ?? 0,
      name: json['name'] ?? 'Unknown',
      profilePath: json['profile_path'],
      department: json['department'] ?? '',
      job: json['job'] ?? '',
    );
  }
}
