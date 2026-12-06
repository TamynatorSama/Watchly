import 'package:flutter/material.dart';
import '../models/local_profile.dart';

/// Displays the user's locally chosen avatar icon and accent color.
class ProfileAvatar extends StatelessWidget {
  final LocalProfile profile;
  final double radius;
  final bool showBorder;

  const ProfileAvatar({
    super.key,
    required this.profile,
    this.radius = 48,
    this.showBorder = true,
  });

  @override
  Widget build(BuildContext context) {
    final color = profile.avatarColor;
    final diameter = radius * 2;

    return Container(
      width: diameter,
      height: diameter,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          colors: [
            color.withValues(alpha: 0.38),
            color.withValues(alpha: 0.16),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: showBorder
            ? Border.all(
                color: color.withValues(alpha: 0.75),
                width: radius >= 36 ? 2.2 : 1.5,
              )
            : null,
      ),
      child: Center(
        child: Icon(
          profile.avatarIcon,
          size: radius * 0.96,
          color: Colors.white,
        ),
      ),
    );
  }
}
