import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/theme.dart';

/// TMDB poster with a local fallback when there's no poster or it fails.
class PosterImage extends StatelessWidget {
  final String? posterPath;
  final double iconSize;

  const PosterImage(this.posterPath, {super.key, this.iconSize = 40});

  @override
  Widget build(BuildContext context) {
    final path = posterPath;
    if (path == null) return _placeholder();
    return Image.network(
      '${ApiConstants.tmdbImageBaseUrl}$path',
      fit: BoxFit.cover,
      errorBuilder: (context, error, stackTrace) => _placeholder(),
    );
  }

  Widget _placeholder() {
    return Container(
      color: AppTheme.backgroundSecondary,
      alignment: Alignment.center,
      child: Icon(Icons.movie, color: AppTheme.textSecondary, size: iconSize),
    );
  }
}
