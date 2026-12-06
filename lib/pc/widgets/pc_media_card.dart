import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/media_item.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/shimmer_loading.dart';
import '../screens/pc_movie_details_screen.dart';
import '../screens/pc_player_screen.dart';

/// Desktop-first media poster card with hover zoom, accent border, quick play,
/// and optional remove action.
class PcMediaCard extends StatefulWidget {
  final MediaItem item;
  final double width;
  final double aspectRatio;
  final int? rank;
  final bool showTypeBadge;
  final VoidCallback? onTap;
  final VoidCallback? onReturn;
  final VoidCallback? onRemove;
  final bool showQuickPlay;

  const PcMediaCard({
    super.key,
    required this.item,
    this.width = 175,
    this.aspectRatio = 2 / 3,
    this.rank,
    this.showTypeBadge = false,
    this.onTap,
    this.onReturn,
    this.onRemove,
    this.showQuickPlay = true,
  });

  @override
  State<PcMediaCard> createState() => _PcMediaCardState();
}

class _PcMediaCardState extends State<PcMediaCard> {
  bool _hovered = false;

  void _openDetails() {
    if (widget.onTap != null) {
      widget.onTap!();
      return;
    }
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PcMovieDetailsScreen(item: widget.item),
      ),
    ).then((_) => widget.onReturn?.call());
  }

  void _quickPlay() {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => PcPlayerScreen(
          tmdbId: widget.item.id,
          isMovie: widget.item.isMovie,
          mediaItem: widget.item,
        ),
      ),
    ).then((_) => widget.onReturn?.call());
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.item.releaseDate.length >= 4
        ? widget.item.releaseDate.substring(0, 4)
        : '';

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: _openDetails,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final boundedHeight = constraints.hasBoundedHeight;
            final posterCard = AnimatedScale(
              scale: _hovered ? 1.035 : 1.0,
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOutCubic,
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  color: AppTheme.backgroundSecondary,
                  border: Border.all(
                    color: _hovered
                        ? AppTheme.primaryAccent
                        : Colors.white.withValues(alpha: 0.08),
                    width: _hovered ? 2 : 1,
                  ),
                  boxShadow: _hovered
                      ? [
                          BoxShadow(
                            color: AppTheme.primaryAccent.withValues(
                              alpha: 0.28,
                            ),
                            blurRadius: 22,
                            offset: const Offset(0, 8),
                          ),
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.5),
                            blurRadius: 14,
                            offset: const Offset(0, 6),
                          ),
                        ]
                      : [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.25),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                ),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(12),
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      PosterImage(widget.item.posterPath),

                      // Hover dark scrim + quick play button
                      AnimatedOpacity(
                        opacity: _hovered ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 160),
                        child: Container(
                          color: Colors.black.withValues(alpha: 0.45),
                          child: widget.showQuickPlay
                              ? Center(
                                  child: Tooltip(
                                    message: 'Play Now',
                                    child: InkWell(
                                      onTap: _quickPlay,
                                      customBorder: const CircleBorder(),
                                      child: Container(
                                        width: 48,
                                        height: 48,
                                        decoration: BoxDecoration(
                                          color: AppTheme.primaryAccent,
                                          shape: BoxShape.circle,
                                          boxShadow: [
                                            BoxShadow(
                                              color: AppTheme.primaryAccent
                                                  .withValues(alpha: 0.5),
                                              blurRadius: 16,
                                            ),
                                          ],
                                        ),
                                        child: const Icon(
                                          Icons.play_arrow_rounded,
                                          color: Colors.white,
                                          size: 30,
                                        ),
                                      ),
                                    ),
                                  ),
                                )
                              : null,
                        ),
                      ),

                      // Rating badge (top-left or top-right)
                      if (widget.item.voteAverage > 0)
                        Positioned(
                          top: 8,
                          right: widget.onRemove != null ? null : 8,
                          left: widget.onRemove != null ? 8 : null,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.1),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(
                                  Icons.star_rounded,
                                  color: AppTheme.textHighlight,
                                  size: 13,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  widget.item.voteAverage.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),

                      // Rank badge (for Top 10)
                      if (widget.rank != null)
                        Positioned(
                          top: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryAccent,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              '#${widget.rank}',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),

                      // Optional remove button (top-right)
                      if (widget.onRemove != null)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: AnimatedOpacity(
                            opacity: _hovered ? 1.0 : 0.75,
                            duration: const Duration(milliseconds: 150),
                            child: Tooltip(
                              message: 'Remove',
                              child: InkWell(
                                onTap: widget.onRemove,
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: 28,
                                  height: 28,
                                  decoration: BoxDecoration(
                                    color: Colors.black.withValues(
                                      alpha: 0.78,
                                    ),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.18,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.close_rounded,
                                    color: Colors.white,
                                    size: 15,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),

                      // Optional Media Type pill (bottom-left)
                      if (widget.showTypeBadge)
                        Positioned(
                          bottom: 8,
                          left: 8,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.black.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              widget.item.isMovie ? 'Movie' : 'TV',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            );

            return SizedBox(
              width: widget.width,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize:
                    boundedHeight ? MainAxisSize.max : MainAxisSize.min,
                children: [
                  // Poster frame: flexes to available height in grids to avoid overflow
                  if (boundedHeight)
                    Expanded(child: posterCard)
                  else
                    AspectRatio(
                      aspectRatio: widget.aspectRatio,
                      child: posterCard,
                    ),
                  const SizedBox(height: 10),
                  // Title below poster (clean desktop typography)
                  Text(
                    widget.item.title,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: _hovered
                              ? AppTheme.textPrimary
                              : AppTheme.textPrimary.withValues(alpha: 0.92),
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (year.isNotEmpty) ...[
                    const SizedBox(height: 2),
                    Text(
                      '$year • ${widget.item.isMovie ? 'Movie' : 'TV Series'}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: AppTheme.textSecondary,
                            fontSize: 12,
                          ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}

/// Wide 16:9 backdrop card ideal for "Continue Watching" on desktop.
class PcWideBackdropCard extends StatefulWidget {
  final MediaItem item;
  final double width;
  final String? badgeLabel;
  final VoidCallback? onTap;
  final VoidCallback? onPlay;
  final VoidCallback? onRemove;

  const PcWideBackdropCard({
    super.key,
    required this.item,
    this.width = 290,
    this.badgeLabel,
    this.onTap,
    this.onPlay,
    this.onRemove,
  });

  @override
  State<PcWideBackdropCard> createState() => _PcWideBackdropCardState();
}

class _PcWideBackdropCardState extends State<PcWideBackdropCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final imageUrl = widget.item.backdropPath != null
        ? '${ApiConstants.tmdbBackdropUrl}${widget.item.backdropPath}'
        : (widget.item.posterPath != null
            ? '${ApiConstants.tmdbImageBaseUrl}${widget.item.posterPath}'
            : null);

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: SizedBox(
          width: widget.width,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              AnimatedScale(
                scale: _hovered ? 1.03 : 1.0,
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOutCubic,
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(14),
                      color: AppTheme.backgroundSecondary,
                      border: Border.all(
                        color: _hovered
                            ? AppTheme.primaryAccent
                            : Colors.white.withValues(alpha: 0.08),
                        width: _hovered ? 2 : 1,
                      ),
                      boxShadow: _hovered
                          ? [
                              BoxShadow(
                                color: AppTheme.primaryAccent.withValues(
                                  alpha: 0.25,
                                ),
                                blurRadius: 20,
                                offset: const Offset(0, 6),
                              ),
                            ]
                          : null,
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (imageUrl != null)
                            Image.network(
                              imageUrl,
                              fit: BoxFit.cover,
                              loadingBuilder: (_, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return const ImageShimmer();
                              },
                              errorBuilder: (_, _, _) => Container(
                                color: AppTheme.backgroundSecondary,
                                child: const Icon(
                                  Icons.movie_rounded,
                                  color: AppTheme.textSecondary,
                                  size: 40,
                                ),
                              ),
                            )
                          else
                            Container(
                              color: AppTheme.backgroundSecondary,
                              child: const Icon(
                                Icons.movie_rounded,
                                color: AppTheme.textSecondary,
                                size: 40,
                              ),
                            ),

                          // Subtle bottom gradient
                          Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.bottomCenter,
                                end: Alignment.topCenter,
                                colors: [
                                  Colors.black.withValues(alpha: 0.8),
                                  Colors.transparent,
                                ],
                                stops: const [0.0, 0.65],
                              ),
                            ),
                          ),

                          // Center play icon on hover
                          AnimatedOpacity(
                            opacity: _hovered ? 1.0 : 0.85,
                            duration: const Duration(milliseconds: 150),
                            child: Center(
                              child: InkWell(
                                onTap: widget.onPlay ?? widget.onTap,
                                customBorder: const CircleBorder(),
                                child: Container(
                                  width: 46,
                                  height: 46,
                                  decoration: BoxDecoration(
                                    color: _hovered
                                        ? AppTheme.primaryAccent
                                        : Colors.black.withValues(alpha: 0.65),
                                    shape: BoxShape.circle,
                                    border: Border.all(
                                      color: Colors.white.withValues(
                                        alpha: 0.25,
                                      ),
                                    ),
                                  ),
                                  child: const Icon(
                                    Icons.play_arrow_rounded,
                                    color: Colors.white,
                                    size: 28,
                                  ),
                                ),
                              ),
                            ),
                          ),

                          // Episode progress badge (top-left) for TV shows
                          if (widget.badgeLabel != null)
                            Positioned(
                              top: 8,
                              left: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.78),
                                  borderRadius: BorderRadius.circular(6),
                                  border: Border.all(
                                    color: AppTheme.primaryAccent
                                        .withValues(alpha: 0.55),
                                  ),
                                ),
                                child: Text(
                                  widget.badgeLabel!,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ),

                          // Remove button
                          if (widget.onRemove != null)
                            Positioned(
                              top: 8,
                              right: 8,
                              child: AnimatedOpacity(
                                opacity: _hovered ? 1.0 : 0.0,
                                duration: const Duration(milliseconds: 150),
                                child: Tooltip(
                                  message: 'Remove from Continue Watching',
                                  child: InkWell(
                                    onTap: widget.onRemove,
                                    customBorder: const CircleBorder(),
                                    child: Container(
                                      width: 28,
                                      height: 28,
                                      decoration: BoxDecoration(
                                        color: Colors.black.withValues(
                                          alpha: 0.8,
                                        ),
                                        shape: BoxShape.circle,
                                      ),
                                      child: const Icon(
                                        Icons.close_rounded,
                                        color: Colors.white,
                                        size: 16,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                            ),

                          // Title overlay bottom-left
                          Positioned(
                            left: 12,
                            right: 12,
                            bottom: 10,
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    widget.item.title,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w600,
                                    ),
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                const Icon(
                                  Icons.star_rounded,
                                  color: AppTheme.textHighlight,
                                  size: 14,
                                ),
                                const SizedBox(width: 3),
                                Text(
                                  widget.item.voteAverage.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
