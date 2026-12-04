import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../core/theme.dart';
import '../screens/movie_details_screen.dart';
import 'poster_image.dart';

class MoviePosterCard extends StatelessWidget {
  final MediaItem item;
  final double width;
  final double height;
  final bool showMetadata;
  final VoidCallback? onReturn;

  const MoviePosterCard({
    super.key,
    required this.item,
    this.width = 140,
    this.height = 210,
    this.showMetadata = false,
    this.onReturn,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(item: item),
          ),
        ).then((_) {
          if (onReturn != null) onReturn!();
        });
      },
      child: Container(
        width: width,
        height: height,
        margin: const EdgeInsets.only(right: 16),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: AppTheme.backgroundSecondary,
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            // Poster Image
            ClipRRect(
              borderRadius: BorderRadius.circular(16),
              child: PosterImage(item.posterPath),
            ),

            // Optional Gradient & Metadata Overlay
            if (showMetadata)
              Positioned(
                bottom: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: const BorderRadius.vertical(
                      bottom: Radius.circular(16),
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.bottomCenter,
                      end: Alignment.topCenter,
                      colors: [
                        Colors.black.withValues(alpha: 0.9),
                        Colors.transparent,
                      ],
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          const Icon(
                            Icons.star,
                            color: AppTheme.textHighlight,
                            size: 14,
                          ),
                          const SizedBox(width: 4),
                          Text(
                            item.voteAverage.toStringAsFixed(1),
                            style: Theme.of(context).textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
