import 'dart:math';
import 'dart:ui';
import 'package:flutter/material.dart';
import '../core/theme.dart';
import '../core/constants.dart';
import '../models/media_item.dart';
import '../services/tmdb_service.dart';
import '../widgets/shimmer_loading.dart';
import 'movie_details_screen.dart';

class DiscoverScreen extends StatefulWidget {
  const DiscoverScreen({super.key});

  @override
  State<DiscoverScreen> createState() => _DiscoverScreenState();
}

class _DiscoverScreenState extends State<DiscoverScreen> {
  final TmdbService _tmdbService = TmdbService();
  final PageController _pageController = PageController(viewportFraction: 0.72);
  final Random _random = Random();

  bool _showMovies = true;
  bool _isLoading = true;
  String _currentGenreName = '';
  List<MediaItem> _items = [];
  int _currentPage = 0;

  // All genre IDs for movies and TV
  final List<Map<String, dynamic>> _movieGenres = [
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

  final List<Map<String, dynamic>> _tvGenres = [
    {'id': 10759, 'name': 'Action & Adventure'},
    {'id': 16, 'name': 'Animation'},
    {'id': 35, 'name': 'Comedy'},
    {'id': 80, 'name': 'Crime'},
    {'id': 18, 'name': 'Drama'},
    {'id': 10765, 'name': 'Sci-Fi & Fantasy'},
    {'id': 9648, 'name': 'Mystery'},
    {'id': 10768, 'name': 'War & Politics'},
  ];

  @override
  void initState() {
    super.initState();
    _loadRandomGenre();
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadRandomGenre() async {
    setState(() => _isLoading = true);

    final genres = _showMovies ? _movieGenres : _tvGenres;
    final randomGenre = genres[_random.nextInt(genres.length)];
    _currentGenreName = randomGenre['name'];

    try {
      final results = await _tmdbService.getByGenre(
        randomGenre['id'],
        isMovie: _showMovies,
      );
      if (!mounted) return;
      setState(() {
        _items = results.where((item) => item.posterPath != null).toList();
        _currentPage = 0;
        _isLoading = false;
      });
      // Reset page controller
      if (_pageController.hasClients) {
        _pageController.jumpToPage(0);
      }
    } catch (e) {
      debugPrint('Error loading discover: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final currentItem =
        _items.isNotEmpty && _currentPage < _items.length
            ? _items[_currentPage]
            : null;

    return Scaffold(
      backgroundColor: AppTheme.backgroundMain,
      body: Stack(
        children: [
          // ===== BLURRED BACKDROP =====
          if (currentItem != null)
            AnimatedSwitcher(
              duration: const Duration(milliseconds: 500),
              child: Container(
                key: ValueKey(currentItem.posterPath),
                width: double.infinity,
                height: double.infinity,
                decoration: BoxDecoration(
                  image: DecorationImage(
                    image: NetworkImage(
                      // Same size as the card, so it's already cached; it's
                      // heavily blurred, so full resolution is wasted.
                      '${ApiConstants.tmdbImageBaseUrl}${currentItem.posterPath}',
                    ),
                    fit: BoxFit.cover,
                  ),
                ),
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 30, sigmaY: 30),
                  child: Container(
                    color: Colors.black.withValues(alpha: 0.55),
                  ),
                ),
              ),
            ),

          // ===== CONTENT =====
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Header + Toggle
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 16, 24, 0),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Discover',
                        style: Theme.of(context)
                            .textTheme
                            .displaySmall
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      // TV / Movie Toggle
                      Container(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.1),
                          borderRadius: BorderRadius.circular(24),
                        ),
                        child: Row(
                          children: [
                            _buildToggle('Movies', _showMovies),
                            _buildToggle('TV', !_showMovies),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 12),

                // Genre label + Shuffle
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryAccent.withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: AppTheme.primaryAccent.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Text(
                          _currentGenreName,
                          style: const TextStyle(
                            color: AppTheme.primaryAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      GestureDetector(
                        onTap: _loadRandomGenre,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.1),
                            shape: BoxShape.circle,
                          ),
                          child: const Icon(
                            Icons.shuffle_rounded,
                            color: Colors.white70,
                            size: 18,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 24),

                // ===== CAROUSEL =====
                Expanded(
                  child: _isLoading
                      ? const Center(
                          child: ShimmerEffect(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                ShimmerBox(
                                  width: 260,
                                  height: 380,
                                  borderRadius: 24,
                                ),
                                SizedBox(height: 20),
                                ShimmerBox(
                                  width: 190,
                                  height: 20,
                                  borderRadius: 6,
                                ),
                                SizedBox(height: 10),
                                ShimmerBox(
                                  width: 120,
                                  height: 14,
                                  borderRadius: 6,
                                ),
                              ],
                            ),
                          ),
                        )
                      : _items.isEmpty
                          ? const Center(
                              child: Text(
                                'No titles found',
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            )
                          : Column(
                              children: [
                                // Card carousel
                                Expanded(
                                  child: PageView.builder(
                                    controller: _pageController,
                                    itemCount: _items.length,
                                    onPageChanged: (index) {
                                      setState(() => _currentPage = index);
                                    },
                                    itemBuilder: (context, index) {
                                      return _buildCarouselCard(index);
                                    },
                                  ),
                                ),

                                // Info below carousel
                                if (currentItem != null)
                                  Padding(
                                    padding: const EdgeInsets.fromLTRB(
                                      32,
                                      8,
                                      32,
                                      16,
                                    ),
                                    child: Column(
                                      children: [
                                        Text(
                                          currentItem.title,
                                          style: Theme.of(context)
                                              .textTheme
                                              .headlineMedium
                                              ?.copyWith(
                                                fontWeight: FontWeight.bold,
                                              ),
                                          textAlign: TextAlign.center,
                                          maxLines: 2,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          mainAxisAlignment:
                                              MainAxisAlignment.center,
                                          children: [
                                            const Icon(
                                              Icons.star_rounded,
                                              color: AppTheme.textHighlight,
                                              size: 18,
                                            ),
                                            const SizedBox(width: 4),
                                            Text(
                                              currentItem.voteAverage
                                                  .toStringAsFixed(1),
                                              style: const TextStyle(
                                                color: Colors.white,
                                                fontWeight: FontWeight.bold,
                                                fontSize: 14,
                                              ),
                                            ),
                                            const SizedBox(width: 16),
                                            Text(
                                              currentItem.releaseDate.length >= 4
                                                  ? currentItem.releaseDate.substring(0, 4)
                                                  : '',
                                              style: const TextStyle(
                                                color: AppTheme.textSecondary,
                                                fontSize: 14,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 16),
                                        // Watch Now button
                                        SizedBox(
                                          width: 180,
                                          child: ElevatedButton.icon(
                                            onPressed: () {
                                              Navigator.push(
                                                context,
                                                MaterialPageRoute(
                                                  builder: (context) =>
                                                      MovieDetailsScreen(
                                                        item: currentItem,
                                                      ),
                                                ),
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.play_arrow_rounded,
                                              size: 20,
                                            ),
                                            label: const Text('View Details'),
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppTheme.primaryAccent,
                                              foregroundColor: Colors.white,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    vertical: 12,
                                                  ),
                                              shape: RoundedRectangleBorder(
                                                borderRadius:
                                                    BorderRadius.circular(28),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),

                                // Page indicator dots
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 8),
                                  child: Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: List.generate(
                                      _items.length.clamp(0, 10),
                                      (index) => AnimatedContainer(
                                        duration:
                                            const Duration(milliseconds: 250),
                                        margin: const EdgeInsets.symmetric(
                                          horizontal: 3,
                                        ),
                                        width:
                                            _currentPage == index ? 20 : 6,
                                        height: 6,
                                        decoration: BoxDecoration(
                                          color: _currentPage == index
                                              ? AppTheme.primaryAccent
                                              : Colors.white.withValues(alpha: 0.25),
                                          borderRadius:
                                              BorderRadius.circular(3),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ===== CAROUSEL CARD =====
  Widget _buildCarouselCard(int index) {
    final item = _items[index];

    return AnimatedBuilder(
      animation: _pageController,
      builder: (context, child) {
        double value = 1.0;
        if (_pageController.position.haveDimensions) {
          value = (_pageController.page ?? 0) - index;
          value = (1 - (value.abs() * 0.3)).clamp(0.0, 1.0);
        }

        return Center(
          child: Transform.scale(
            scale: Curves.easeOut.transform(value),
            child: child,
          ),
        );
      },
      child: GestureDetector(
        onTap: () {
          Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => MovieDetailsScreen(item: item),
            ),
          );
        },
        child: Container(
          margin: const EdgeInsets.symmetric(horizontal: 8, vertical: 16),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: AppTheme.primaryAccent.withValues(alpha: 0.15),
                blurRadius: 30,
                spreadRadius: 2,
                offset: const Offset(0, 10),
              ),
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.4),
                blurRadius: 20,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Poster image
                Image.network(
                  '${ApiConstants.tmdbImageBaseUrl}${item.posterPath}',
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Container(
                    color: AppTheme.backgroundSecondary,
                    child: const Icon(
                      Icons.movie,
                      color: AppTheme.textSecondary,
                      size: 60,
                    ),
                  ),
                ),

                // Glassmorphic border effect
                Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.15),
                      width: 1.5,
                    ),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        Colors.white.withValues(alpha: 0.1),
                        Colors.transparent,
                        Colors.transparent,
                        Colors.white.withValues(alpha: 0.05),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ===== TOGGLE =====
  Widget _buildToggle(String label, bool isSelected) {
    return GestureDetector(
      onTap: () {
        final wantsMovies = label == 'Movies';
        if (_showMovies != wantsMovies) {
          setState(() => _showMovies = wantsMovies);
          _loadRandomGenre();
        }
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected
              ? AppTheme.primaryAccent
              : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.white54,
            fontWeight: FontWeight.w600,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

