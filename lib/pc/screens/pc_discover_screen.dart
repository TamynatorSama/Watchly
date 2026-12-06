import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/media_item.dart';
import '../../services/tmdb_service.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_media_card.dart';
import 'pc_movie_details_screen.dart';
import 'pc_player_screen.dart';

class PcDiscoverScreen extends StatefulWidget {
  const PcDiscoverScreen({super.key});

  @override
  State<PcDiscoverScreen> createState() => _PcDiscoverScreenState();
}

class _PcDiscoverScreenState extends State<PcDiscoverScreen> {
  final TmdbService _tmdbService = TmdbService();
  final Random _random = Random();

  bool _showMovies = true;
  bool _isLoading = true;
  int _selectedGenreId = 28;
  String _selectedGenreName = 'Action';
  List<MediaItem> _items = [];
  int _spotlightIndex = 0;

  static const List<Map<String, dynamic>> _movieGenres = [
    {'id': 28, 'name': 'Action'},
    {'id': 12, 'name': 'Adventure'},
    {'id': 16, 'name': 'Animation'},
    {'id': 35, 'name': 'Comedy'},
    {'id': 80, 'name': 'Crime'},
    {'id': 18, 'name': 'Drama'},
    {'id': 14, 'name': 'Fantasy'},
    {'id': 27, 'name': 'Horror'},
    {'id': 9648, 'name': 'Mystery'},
    {'id': 878, 'name': 'Sci-Fi'},
    {'id': 53, 'name': 'Thriller'},
    {'id': 10752, 'name': 'War'},
  ];

  static const List<Map<String, dynamic>> _tvGenres = [
    {'id': 10759, 'name': 'Action & Adventure'},
    {'id': 16, 'name': 'Animation'},
    {'id': 35, 'name': 'Comedy'},
    {'id': 80, 'name': 'Crime'},
    {'id': 18, 'name': 'Drama'},
    {'id': 10765, 'name': 'Sci-Fi & Fantasy'},
    {'id': 9648, 'name': 'Mystery'},
    {'id': 10768, 'name': 'War & Politics'},
  ];

  List<Map<String, dynamic>> get _currentGenres =>
      _showMovies ? _movieGenres : _tvGenres;

  @override
  void initState() {
    super.initState();
    _loadRandomGenre();
  }

  Future<void> _loadRandomGenre() async {
    final genres = _currentGenres;
    final pick = genres[_random.nextInt(genres.length)];
    await _loadGenre(pick['id'] as int, pick['name'] as String);
  }

  Future<void> _loadGenre(int genreId, String genreName) async {
    setState(() {
      _selectedGenreId = genreId;
      _selectedGenreName = genreName;
      _isLoading = true;
    });

    try {
      final results = await _tmdbService.getByGenre(
        genreId,
        isMovie: _showMovies,
      );
      if (!mounted) return;
      setState(() {
        _items = results.where((item) => item.posterPath != null).toList();
        _spotlightIndex = 0;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('PC Discover load error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  void _toggleType(bool movies) {
    if (_showMovies == movies) return;
    setState(() => _showMovies = movies);
    _loadRandomGenre();
  }

  @override
  Widget build(BuildContext context) {
    final spotlight = _items.isNotEmpty && _spotlightIndex < _items.length
        ? _items[_spotlightIndex]
        : null;

    return ClipRect(
      child: Stack(
        children: [
          // Ambient blurred backdrop (clipped so BackdropFilter never bleeds over the sidebar)
          if (spotlight != null && spotlight.posterPath != null)
            Positioned.fill(
              child: ClipRect(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 500),
                  child: Container(
                    key: ValueKey(spotlight.id),
                    decoration: BoxDecoration(
                      image: DecorationImage(
                        image: NetworkImage(
                          '${ApiConstants.tmdbImageBaseUrl}${spotlight.posterPath}',
                        ),
                        fit: BoxFit.cover,
                      ),
                    ),
                    child: BackdropFilter(
                      filter: ImageFilter.blur(sigmaX: 40, sigmaY: 40),
                      child: Container(
                        color: AppTheme.backgroundMain.withValues(alpha: 0.82),
                      ),
                    ),
                  ),
                ),
              ),
            ),

          // Main foreground layout
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header bar
              Padding(
                padding: const EdgeInsets.fromLTRB(36, 28, 36, 14),
                child: Row(
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Discover',
                          style: Theme.of(context).textTheme.displaySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Browse $_selectedGenreName ${_showMovies ? 'Movies' : 'TV Shows'}',
                          style: Theme.of(context).textTheme.bodyMedium,
                        ),
                      ],
                    ),
                    const Spacer(),

                    // Shuffle button
                    OutlinedButton.icon(
                      onPressed: _loadRandomGenre,
                      icon: const Icon(Icons.shuffle_rounded, size: 18),
                      label: const Text('Surprise Me'),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.white,
                        side: BorderSide(
                          color: Colors.white.withValues(alpha: 0.16),
                        ),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 18,
                          vertical: 14,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),

                    // Movies / TV segmented toggle
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: AppTheme.backgroundSecondary,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.08),
                        ),
                      ),
                      child: Row(
                        children: [
                          _buildSegment(
                            'Movies',
                            _showMovies,
                            () => _toggleType(true),
                          ),
                          _buildSegment(
                            'TV Shows',
                            !_showMovies,
                            () => _toggleType(false),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // Genre selector chips
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 36),
                child: Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _currentGenres.map((g) {
                    final id = g['id'] as int;
                    final name = g['name'] as String;
                    final selected = id == _selectedGenreId;
                    return MouseRegion(
                      cursor: SystemMouseCursors.click,
                      child: GestureDetector(
                        onTap: () => _loadGenre(id, name),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 160),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 7,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? AppTheme.primaryAccent
                                : Colors.white.withValues(alpha: 0.06),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: selected
                                  ? AppTheme.primaryAccent
                                  : Colors.white.withValues(alpha: 0.1),
                            ),
                          ),
                          child: Text(
                            name,
                            style: TextStyle(
                              color: selected
                                  ? Colors.white
                                  : AppTheme.textSecondary,
                              fontSize: 13,
                              fontWeight: selected
                                  ? FontWeight.w600
                                  : FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
              ),

              const SizedBox(height: 20),

              // Main split stage: Spotlight (left) + Grid (right)
              Expanded(
                child: _isLoading
                    ? const PosterGridShimmer(
                        maxCrossAxisExtent: 205,
                        childAspectRatio: 0.62,
                        crossAxisSpacing: 20,
                        mainAxisSpacing: 24,
                        padding: EdgeInsets.fromLTRB(36, 0, 36, 24),
                        showLabels: true,
                      )
                    : _items.isEmpty
                    ? const Center(
                        child: Text(
                          'No titles found for this genre.',
                          style: TextStyle(color: AppTheme.textSecondary),
                        ),
                      )
                    : Padding(
                        padding: const EdgeInsets.fromLTRB(36, 0, 36, 24),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Left Spotlight Panel
                            if (spotlight != null)
                              SizedBox(
                                width: 340,
                                child: _buildSpotlightCard(context, spotlight),
                              ),
                            const SizedBox(width: 28),

                            // Right Multi-Column Grid
                            Expanded(
                              child: GridView.builder(
                                gridDelegate:
                                    const SliverGridDelegateWithMaxCrossAxisExtent(
                                      maxCrossAxisExtent: 195,
                                      childAspectRatio: 0.54,
                                      crossAxisSpacing: 18,
                                      mainAxisSpacing: 20,
                                    ),
                                itemCount: _items.length,
                                itemBuilder: (context, index) {
                                  final item = _items[index];
                                  return PcMediaCard(
                                    item: item,
                                    onTap: () {
                                      if (_spotlightIndex == index) {
                                        Navigator.push(
                                          context,
                                          MaterialPageRoute(
                                            builder: (_) =>
                                                PcMovieDetailsScreen(
                                                  item: item,
                                                ),
                                          ),
                                        );
                                      } else {
                                        setState(() => _spotlightIndex = index);
                                      }
                                    },
                                  );
                                },
                              ),
                            ),
                          ],
                        ),
                      ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSpotlightCard(BuildContext context, MediaItem item) {
    final year = item.releaseDate.length >= 4
        ? item.releaseDate.substring(0, 4)
        : '';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.backgroundSecondary.withValues(alpha: 0.78),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: SingleChildScrollView(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Poster (constrained height so Play/Details stay visible)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 330),
                child: AspectRatio(
                  aspectRatio: 2 / 3,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(14),
                    child: PosterImage(item.posterPath),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            // Title
            Text(
              item.title,
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.bold),
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),

            // Rating & Year
            Row(
              children: [
                const Icon(
                  Icons.star_rounded,
                  color: AppTheme.textHighlight,
                  size: 18,
                ),
                const SizedBox(width: 4),
                Text(
                  item.voteAverage.toStringAsFixed(1),
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                if (year.isNotEmpty) ...[
                  const SizedBox(width: 12),
                  Text(
                    year,
                    style: const TextStyle(
                      color: AppTheme.textSecondary,
                      fontSize: 13.5,
                    ),
                  ),
                ],
                const Spacer(),
                Text(
                  _selectedGenreName,
                  style: const TextStyle(
                    color: AppTheme.primaryAccent,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            if (item.overview.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(
                item.overview,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: Colors.white70,
                  height: 1.5,
                  fontSize: 13,
                ),
                maxLines: 5,
                overflow: TextOverflow.ellipsis,
              ),
            ],
            const SizedBox(height: 18),

            // Buttons
            Row(
              children: [
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PcPlayerScreen(
                            tmdbId: item.id,
                            isMovie: item.isMovie,
                            mediaItem: item,
                          ),
                        ),
                      );
                    },
                    icon: const Icon(Icons.play_arrow_rounded, size: 20),
                    label: const Text('Play'),
                    style: ElevatedButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => PcMovieDetailsScreen(item: item),
                        ),
                      );
                    },
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: BorderSide(
                        color: Colors.white.withValues(alpha: 0.2),
                      ),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: const Text('Details'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSegment(String label, bool selected, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppTheme.textSecondary,
              fontWeight: FontWeight.w600,
              fontSize: 13,
            ),
          ),
        ),
      ),
    );
  }
}
