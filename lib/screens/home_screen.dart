import 'dart:async';
import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../models/watch_history_item.dart';
import '../services/tmdb_service.dart';
import '../services/watch_history_service.dart';
import '../services/my_list_service.dart';
import '../services/supabase_service.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import 'movie_details_screen.dart';
import 'player_screen.dart';
import '../widgets/movie_poster_card.dart';
import '../widgets/poster_image.dart';
import '../widgets/shimmer_loading.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  final TmdbService _tmdbService = TmdbService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();
  final MyListService _myListService = MyListService();

  List<MediaItem> _featuredMovies = []; // Top 5 for hero
  List<MediaItem> _top10Movies = []; // Top 10 popular
  List<MediaItem> _top10TVShows = []; // Top 10 TV shows
  List<MediaItem> _newReleases = []; // Trending TV / new content
  List<WatchHistoryItem> _continueWatching = [];

  bool _isLoading = true;
  bool _loadFailed = false;
  bool _currentHeroInList = false;

  // Hero auto-scroll
  late PageController _heroPageController;
  int _currentHeroPage = 0;
  Timer? _heroTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WatchHistoryService.revisionNotifier.addListener(_refreshWatchHistory);
    MyListService.revisionNotifier.addListener(_checkHeroInList);
    _heroPageController = PageController();
    _fetchData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    WatchHistoryService.revisionNotifier.removeListener(_refreshWatchHistory);
    MyListService.revisionNotifier.removeListener(_checkHeroInList);
    _heroTimer?.cancel();
    _heroPageController.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      if (SupabaseService.isSignedIn) {
        SupabaseService.syncIfStale();
      }
      _refreshWatchHistory();
    }
  }

  void _startHeroAutoScroll() {
    _heroTimer?.cancel();
    _heroTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_featuredMovies.isEmpty) return;
      final nextPage = (_currentHeroPage + 1) % _featuredMovies.length;
      _heroPageController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 600),
        curve: Curves.easeInOut,
      );
    });
  }

  Future<void> _fetchData() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final results = await Future.wait([
        _tmdbService.getTrending(isMovie: true),
        _tmdbService.getPopular(isMovie: true),
        _tmdbService.getTrending(isMovie: false),
        _tmdbService.getPopular(isMovie: false),
      ]);

      final history = await _watchHistoryService.getWatchHistory();
      if (!mounted) return;

      setState(() {
        final trending = results[0];
        _featuredMovies = trending.take(5).toList();
        _top10Movies = results[1].take(10).toList();
        _newReleases = results[2];
        _top10TVShows = results[3].take(10).toList();
        _continueWatching = history.take(10).toList();
        _isLoading = false;
      });

      _startHeroAutoScroll();
      _checkHeroInList();
    } catch (e) {
      debugPrint('Error fetching data: $e');
      if (mounted) {
        setState(() {
          _isLoading = false;
          _loadFailed = true;
        });
      }
    }
  }

  Future<void> _refreshWatchHistory() async {
    final history = await _watchHistoryService.getWatchHistory();
    if (!mounted) return;
    setState(() {
      _continueWatching = history.take(10).toList();
    });
  }

  Future<void> _handlePullToRefresh() async {
    if (SupabaseService.isSignedIn) {
      await SupabaseService.syncNow();
    }
    await _fetchData();
  }

  Future<void> _checkHeroInList() async {
    if (_featuredMovies.isEmpty) return;
    final item = _featuredMovies[_currentHeroPage];
    final inList = await _myListService.isInList(
      item.id,
      isMovie: item.isMovie,
    );
    if (mounted) setState(() => _currentHeroInList = inList);
  }

  Future<void> _toggleHeroInList() async {
    if (_featuredMovies.isEmpty) return;
    final item = _featuredMovies[_currentHeroPage];
    final added = await _myListService.toggleItem(item);
    if (mounted) {
      setState(() => _currentHeroInList = added);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added ? 'Added to My List' : 'Removed from My List'),
          duration: const Duration(seconds: 1),
          backgroundColor: AppTheme.backgroundSecondary,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(body: HomeShimmer());
    }

    if (_loadFailed) {
      return Scaffold(
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.wifi_off_rounded,
                color: AppTheme.textSecondary,
                size: 56,
              ),
              const SizedBox(height: 12),
              Text(
                "Couldn't load movies.\nCheck your connection.",
                style: Theme.of(context).textTheme.bodyLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 20),
              ElevatedButton(
                onPressed: _fetchData,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 12,
                  ),
                ),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return Scaffold(
      body: RefreshIndicator(
        color: AppTheme.primaryAccent,
        backgroundColor: AppTheme.backgroundSecondary,
        onRefresh: _handlePullToRefresh,
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeroSection(),
              if (_continueWatching.isNotEmpty) ...[
                const SizedBox(height: 24),
                _buildSectionHeader('Continue Watching'),
                const SizedBox(height: 16),
                _buildContinueWatchingList(),
              ],
              const SizedBox(height: 24),
              _buildSectionHeader('Top 10 Movies This Week'),
              const SizedBox(height: 16),
              _buildTop10List(),
              const SizedBox(height: 28),
              _buildSectionHeader('Top 10 TV Shows'),
              const SizedBox(height: 16),
              _buildTop10List(isTV: true),
              const SizedBox(height: 28),
              _buildSectionHeader('New Releases'),
              const SizedBox(height: 16),
              _buildPosterList(_newReleases),
              const SizedBox(height: 40),
            ],
          ),
        ),
      ),
    );
  }

  // ============================================================
  // HERO SECTION - Full-screen auto-cycling featured movie
  // ============================================================
  Widget _buildHeroSection() {
    if (_featuredMovies.isEmpty) return const SizedBox();

    return SizedBox(
      height: MediaQuery.of(context).size.height * 0.55,
      child: Stack(
        children: [
          // PageView for images
          PageView.builder(
            controller: _heroPageController,
            itemCount: _featuredMovies.length,
            onPageChanged: (index) {
              setState(() => _currentHeroPage = index);
              _checkHeroInList();
            },
            itemBuilder: (context, index) {
              final item = _featuredMovies[index];
              return GestureDetector(
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) => MovieDetailsScreen(item: item),
                    ),
                  ).then((_) => _refreshWatchHistory());
                },
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    // Backdrop image
                    item.backdropPath != null
                        ? Image.network(
                            '${ApiConstants.tmdbBackdropUrl}${item.backdropPath}',
                            fit: BoxFit.cover,
                          )
                        : Container(color: AppTheme.backgroundSecondary),
                    // Gradient overlay
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                          colors: [
                            AppTheme.backgroundMain,
                            AppTheme.backgroundMain.withValues(alpha: 0.6),
                            Colors.transparent,
                          ],
                          stops: const [0.0, 0.35, 0.8],
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Bottom content: title + genre + buttons + dots
          Positioned(
            bottom: 16,
            left: 20,
            right: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Title
                Text(
                  _featuredMovies[_currentHeroPage].title,
                  style: Theme.of(context).textTheme.displaySmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    height: 1.2,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),

                // Rating
                Row(
                  children: [
                    const Icon(
                      Icons.star,
                      color: AppTheme.textHighlight,
                      size: 16,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      _featuredMovies[_currentHeroPage].voteAverage
                          .toStringAsFixed(1),
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Text(
                      _featuredMovies[_currentHeroPage].releaseDate.isNotEmpty
                          ? _featuredMovies[_currentHeroPage].releaseDate
                                .split('-')
                                .first
                          : '',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Buttons + Page dots
                Row(
                  children: [
                    // Play button
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () {
                          final item = _featuredMovies[_currentHeroPage];
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (context) => PlayerScreen(
                                tmdbId: item.id,
                                isMovie: item.isMovie,
                                mediaItem: item,
                              ),
                            ),
                          ).then((_) => _refreshWatchHistory());
                        },
                        icon: const Icon(Icons.play_arrow, size: 22),
                        label: const Text('Play'),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppTheme.primaryAccent,
                          foregroundColor: AppTheme.textPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    // My List button
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: _toggleHeroInList,
                        icon: Icon(
                          _currentHeroInList ? Icons.check : Icons.add,
                          size: 22,
                        ),
                        label: Text(_currentHeroInList ? 'Listed' : 'My List'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppTheme.textPrimary,
                          side: BorderSide(
                            color: _currentHeroInList
                                ? AppTheme.primaryAccent
                                : AppTheme.textSecondary,
                          ),
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(30),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),

                // Page indicator dots
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(_featuredMovies.length, (index) {
                    return AnimatedContainer(
                      duration: const Duration(milliseconds: 300),
                      margin: const EdgeInsets.symmetric(horizontal: 4),
                      width: _currentHeroPage == index ? 24 : 8,
                      height: 8,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(4),
                        color: _currentHeroPage == index
                            ? AppTheme.primaryAccent
                            : AppTheme.textSecondary.withValues(alpha: 0.4),
                      ),
                    );
                  }),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // ============================================================
  // SECTION HEADER
  // ============================================================
  Widget _buildSectionHeader(String title, {VoidCallback? onSeeAll}) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(title, style: Theme.of(context).textTheme.headlineSmall),
          if (onSeeAll != null)
            GestureDetector(
              onTap: onSeeAll,
              child: Text(
                'See all',
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppTheme.primaryAccent),
              ),
            ),
        ],
      ),
    );
  }

  // ============================================================
  // TOP 10 LIST with numbered overlay
  // ============================================================
  Widget _buildTop10List({bool isTV = false}) {
    final items = isTV ? _top10TVShows : _top10Movies;
    if (items.isEmpty) return const SizedBox();

    return SizedBox(
      height: 200,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return GestureDetector(
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (context) => MovieDetailsScreen(item: item),
                ),
              ).then((_) => _refreshWatchHistory());
            },
            child: Container(
              width: 140,
              margin: const EdgeInsets.only(right: 16),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  // Poster card
                  Positioned(
                    right: 0,
                    top: 0,
                    bottom: 0,
                    width: 120,
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16),
                        color: AppTheme.backgroundSecondary,
                      ),
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(16),
                        child: Stack(
                          fit: StackFit.expand,
                          children: [
                            PosterImage(item.posterPath),
                            // Rating badge
                            Positioned(
                              top: 8,
                              right: 8,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 2,
                                ),
                                decoration: BoxDecoration(
                                  color: AppTheme.primaryAccent.withValues(
                                    alpha: 0.9,
                                  ),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  item.voteAverage.toStringAsFixed(1),
                                  style: const TextStyle(
                                    color: AppTheme.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  // Large number overlay
                  Positioned(
                    left: -4,
                    bottom: -8,
                    child: Text(
                      '${index + 1}',
                      style: TextStyle(
                        fontSize: 80,
                        fontWeight: FontWeight.w900,
                        height: 0.9,
                        foreground: Paint()
                          ..style = PaintingStyle.stroke
                          ..strokeWidth = 2
                          ..color = AppTheme.primaryAccent,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  // ============================================================
  // CONTINUE WATCHING LIST (with remove button)
  // ============================================================
  Widget _buildContinueWatchingList() {
    if (_continueWatching.isEmpty) return const SizedBox();

    return SizedBox(
      height: 220,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: _continueWatching.length,
        itemBuilder: (context, index) {
          final item = _continueWatching[index];
          return _buildContinueWatchingCard(item);
        },
      ),
    );
  }

  Widget _buildContinueWatchingCard(WatchHistoryItem entry) {
    final item = entry.toMediaItem();
    return GestureDetector(
      // Details has a Continue button that resumes where you stopped.
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => MovieDetailsScreen(item: item),
          ),
        ).then((_) => _refreshWatchHistory());
      },
      child: Container(
        width: 140,
        height: 210,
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

            // Episode badge (top-left) for TV shows
            if (!entry.isMovie)
              Positioned(
                top: 6,
                left: 6,
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.78),
                    borderRadius: BorderRadius.circular(6),
                    border: Border.all(
                      color: AppTheme.primaryAccent.withValues(alpha: 0.55),
                    ),
                  ),
                  child: Text(
                    'S${entry.season} • E${entry.episode}',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),

            // Remove button (top-right)
            Positioned(
              top: 6,
              right: 6,
              child: GestureDetector(
                onTap: () => _removeFromWatchHistory(entry),
                child: Container(
                  width: 28,
                  height: 28,
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.7),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(
                    Icons.close,
                    color: AppTheme.textPrimary,
                    size: 16,
                  ),
                ),
              ),
            ),

            // Gradient & Metadata Overlay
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

  Future<void> _removeFromWatchHistory(WatchHistoryItem entry) async {
    await _watchHistoryService.removeFromHistory(
      entry.tmdbId,
      isMovie: entry.isMovie,
    );
    _refreshWatchHistory();
  }

  // ============================================================
  // STANDARD POSTER LIST
  // ============================================================
  Widget _buildPosterList(List<MediaItem> items, {bool showMetadata = false}) {
    if (items.isEmpty) return const SizedBox();

    return SizedBox(
      height: 220,
      child: ListView.builder(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        scrollDirection: Axis.horizontal,
        itemCount: items.length,
        itemBuilder: (context, index) {
          final item = items[index];
          return MoviePosterCard(
            item: item,
            showMetadata: showMetadata,
            onReturn: _refreshWatchHistory,
          );
        },
      ),
    );
  }
}
