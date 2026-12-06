import 'package:flutter/material.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../services/app_settings_service.dart';
import 'shimmer_loading.dart';

/// TMDB poster with a shimmer loader and local fallback when there's no poster or it fails.
class PosterImage extends StatelessWidget {
  final String? posterPath;
  final double iconSize;

  const PosterImage(this.posterPath, {super.key, this.iconSize = 40});

  @override
  Widget build(BuildContext context) {
    final path = posterPath;
    if (path == null || path.isEmpty) return _placeholder();
    return ValueListenableBuilder<AppSettings>(
      valueListenable: AppSettingsService.notifier,
      builder: (context, settings, _) {
        final baseUrl = settings.dataSaver
            ? ApiConstants.tmdbImageDataSaverBaseUrl
            : ApiConstants.tmdbImageBaseUrl;
        return Image.network(
          '$baseUrl$path',
          fit: BoxFit.cover,
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const ImageShimmer();
          },
          errorBuilder: (context, error, stackTrace) => _placeholder(),
        );
      },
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
