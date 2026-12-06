import 'dart:async';
import 'package:flutter/material.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/genre.dart';
import '../../models/media_item.dart';
import '../../models/watch_history_item.dart';
import '../../services/my_list_service.dart';
import '../../services/supabase_service.dart';
import '../../services/tmdb_service.dart';
import '../../services/watch_history_service.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_horizontal_carousel.dart';
import '../widgets/pc_media_card.dart';
import 'pc_genre_movies_screen.dart';
import 'pc_movie_details_screen.dart';
import 'pc_player_screen.dart';

class PcHomeScreen extends StatefulWidget {
  final ValueNotifier<int>? activeTabNotifier;
  final int tabIndex;
  final ValueChanged<int>? onNavigateToTab;

  const PcHomeScreen({
    super.key,
    this.activeTabNotifier,
    this.tabIndex = 0,
    this.onNavigateToTab,
  });

  @override
  State<PcHomeScreen> createState() => _PcHomeScreenState();
}

class _PcHomeScreenState extends State<PcHomeScreen>
    with WidgetsBindingObserver {
  final TmdbService _tmdbService = TmdbService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();
  final MyListService _myListService = MyListService();

  List<MediaItem> _featuredMovies = [];
  List<MediaItem> _top10Movies = [];
  List<MediaItem> _top10TVShows = [];
  List<MediaItem> _newReleases = [];
  List<WatchHistoryItem> _continueWatching = [];

  bool _isLoading = true;
  bool _loadFailed = false;
  bool _currentHeroInList = false;
  int _currentHeroIndex = 0;
  Timer? _heroTimer;

  static final List<Genre> _quickGenres = [
    Genre(id: 28, name: 'Action'),
    Genre(id: 878, name: 'Sci-Fi'),
    Genre(id: 35, name: 'Comedy'),
    Genre(id: 53, name: 'Thriller'),
    Genre(id: 18, name: 'Drama'),
    Genre(id: 16, name: 'Animation'),
    Genre(id: 27, name: 'Horror'),
    Genre(id: 80, name: 'Crime'),
    Genre(id: 12, name: 'Adventure'),
    Genre(id: 14, name: 'Fantasy'),
  ];

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.activeTabNotifier?.addListener(_onTabChanged);
    WatchHistoryService.revisionNotifier.addListener(_refreshWatchHistory);
    MyListService.revisionNotifier.addListener(_checkHeroInList);
    _fetchData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    widget.activeTabNotifier?.removeListener(_onTabChanged);
    WatchHistoryService.revisionNotifier.removeListener(_refreshWatchHistory);
    MyListService.revisionNotifier.removeListener(_checkHeroInList);
    _heroTimer?.cancel();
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

  void _onTabChanged() {
    if (widget.activeTabNotifier?.value == widget.tabIndex) {
      if (SupabaseService.isSignedIn) {
        SupabaseService.syncIfStale();
      }
      _refreshWatchHistory();
      _checkHeroInList();
    }
  }

  void _startHeroAutoScroll() {
    _heroTimer?.cancel();
    _heroTimer = Timer.periodic(const Duration(seconds: 7), (_) {
      if (!mounted || _featuredMovies.isEmpty) return;
      final next = (_currentHeroIndex + 1) % _featuredMovies.length;
      setState(() => _currentHeroIndex = next);
      _checkHeroInList();
    });
  }

  void _selectHero(int index) {
    setState(() => _currentHeroIndex = index);
    _checkHeroInList();
    _startHeroAutoScroll();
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
        _featuredMovies = results[0].take(5).toList();
        _top10Movies = results[1].take(10).toList();
        _newReleases = results[2];
        _top10TVShows = results[3].take(10).toList();
        _continueWatching = history.take(10).toList();
        _isLoading = false;
      });

      _startHeroAutoScroll();
      _checkHeroInList();
    } catch (e) {
      debugPrint('PC Home fetch error: $e');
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

  Future<void> _removeFromWatchHistory(WatchHistoryItem entry) async {
    await _watchHistoryService.removeFromHistory(
      entry.tmdbId,
      isMovie: entry.isMovie,
    );
    _refreshWatchHistory();
  }

  Future<void> _checkHeroInList() async {
    if (_featuredMovies.isEmpty) return;
    final item = _featuredMovies[_currentHeroIndex];
    final inList = await _myListService.isInList(
      item.id,
      isMovie: item.isMovie,
    );
    if (mounted) setState(() => _currentHeroInList = inList);
  }

  Future<void> _toggleHeroInList() async {
    if (_featuredMovies.isEmpty) return;
    final item = _featuredMovies[_currentHeroIndex];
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

  void _openDetails(MediaItem item) {
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => PcMovieDetailsScreen(item: item)),
    ).then((_) {
      _refreshWatchHistory();
      _checkHeroInList();
    });
  }

  void _openPlayer(
    MediaItem item, {
    int season = 1,
    int episode = 1,
    bool resumeLatestEpisode = false,
  }) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PcPlayerScreen(
          tmdbId: item.id,
          isMovie: item.isMovie,
          season: season,
          episode: episode,
          mediaItem: item,
          resumeLatestEpisode: resumeLatestEpisode,
        ),
      ),
    ).then((_) => _refreshWatchHistory());
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const PcHomeShimmer();
    }

    if (_loadFailed) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.wifi_off_rounded,
              color: AppTheme.textSecondary,
              size: 56,
            ),
            const SizedBox(height: 14),
            Text(
              "Couldn't load catalog. Check your internet connection.",
              style: Theme.of(context).textTheme.bodyLarge,
            ),
            const SizedBox(height: 20),
            ElevatedButton.icon(
              onPressed: _fetchData,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Retry'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 14,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Cinematic Hero Banner
          _buildHeroBanner(context),

          const SizedBox(height: 24),

          // Quick Genre Filter Row
          _buildGenreChipsBar(context),

          // Continue Watching (Wide 16:9 Desktop Cards)
          if (_continueWatching.isNotEmpty) ...[
            const SizedBox(height: 30),
            PcHorizontalCarousel(
              title: 'Continue Watching',
              subtitle: 'Pick up where you left off',
              height: 175,
              itemCount: _continueWatching.length,
              itemBuilder: (context, index) {
                final entry = _continueWatching[index];
                final item = entry.toMediaItem();
                return PcWideBackdropCard(
                  item: item,
                  badgeLabel: entry.isMovie
                      ? null
                      : 'S${entry.season} • E${entry.episode}',
                  onTap: () => _openDetails(item),
                  onPlay: () => _openPlayer(
                    item,
                    season: entry.season,
                    episode: entry.episode,
                    resumeLatestEpisode: true,
                  ),
                  onRemove: () => _removeFromWatchHistory(entry),
                );
              },
            ),
          ],

          // Top 10 Movies
          const SizedBox(height: 32),
          PcHorizontalCarousel(
            title: 'Top 10 Movies This Week',
            trailing: TextButton(
              onPressed: () => widget.onNavigateToTab?.call(1),
              child: const Text(
                'Explore more →',
                style: TextStyle(color: AppTheme.primaryAccent),
              ),
            ),
            height: 320,
            itemCount: _top10Movies.length,
            itemBuilder: (context, index) {
              return PcMediaCard(
                item: _top10Movies[index],
                rank: index + 1,
                onReturn: _refreshWatchHistory,
              );
            },
          ),

          // Top 10 TV Shows
          const SizedBox(height: 28),
          PcHorizontalCarousel(
            title: 'Top 10 TV Shows',
            trailing: TextButton(
              onPressed: () => widget.onNavigateToTab?.call(1),
              child: const Text(
                'Explore more →',
                style: TextStyle(color: AppTheme.primaryAccent),
              ),
            ),
            height: 320,
            itemCount: _top10TVShows.length,
            itemBuilder: (context, index) {
              return PcMediaCard(
                item: _top10TVShows[index],
                rank: index + 1,
                onReturn: _refreshWatchHistory,
              );
            },
          ),

          // New Releases
          const SizedBox(height: 28),
          PcHorizontalCarousel(
            title: 'Trending & New Releases',
            height: 320,
            itemCount: _newReleases.length,
            itemBuilder: (context, index) {
              return PcMediaCard(
                item: _newReleases[index],
                showTypeBadge: true,
                onReturn: _refreshWatchHistory,
              );
            },
          ),

          const SizedBox(height: 48),
        ],
      ),
    );
  }

  Widget _buildHeroBanner(BuildContext context) {
    if (_featuredMovies.isEmpty) return const SizedBox.shrink();
    final item = _featuredMovies[_currentHeroIndex];
    final year = item.releaseDate.isNotEmpty
        ? item.releaseDate.split('-').first
        : '';

    return SizedBox(
      height: 510,
      width: double.infinity,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // Animated Backdrop
          AnimatedSwitcher(
            duration: const Duration(milliseconds: 600),
            child: item.backdropPath != null
                ? Image.network(
                    '${ApiConstants.tmdbBackdropUrl}${item.backdropPath}',
                    key: ValueKey(item.id),
                    fit: BoxFit.cover,
                    width: double.infinity,
                    height: double.infinity,
                  )
                : Container(
                    key: ValueKey(item.id),
                    color: AppTheme.backgroundSecondary,
                  ),
          ),

          // Left-to-right cinematic gradient scrim
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppTheme.backgroundMain.withValues(alpha: 0.96),
                  AppTheme.backgroundMain.withValues(alpha: 0.72),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.48, 0.85],
              ),
            ),
          ),

          // Bottom-to-top fade into backgroundMain
          Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppTheme.backgroundMain,
                  AppTheme.backgroundMain.withValues(alpha: 0.25),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.25, 0.6],
              ),
            ),
          ),

          // Hero Content (Left) + Featured Selector Strip (Bottom-Right)
          Padding(
            padding: const EdgeInsets.fromLTRB(40, 48, 40, 32),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                // Left Info Column
                Expanded(
                  flex: 6,
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.end,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Trending pill
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: AppTheme.primaryAccent.withValues(alpha: 0.22),
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: AppTheme.primaryAccent.withValues(
                              alpha: 0.5,
                            ),
                          ),
                        ),
                        child: Text(
                          'FEATURED #${_currentHeroIndex + 1} TRENDING',
                          style: const TextStyle(
                            color: AppTheme.primaryAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 1.1,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),

                      // Title
                      Text(
                        item.title,
                        style: Theme.of(context).textTheme.displayLarge
                            ?.copyWith(
                              fontSize: 42,
                              fontWeight: FontWeight.bold,
                              height: 1.12,
                            ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 12),

                      // Rating + Year + Type
                      Row(
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            color: AppTheme.textHighlight,
                            size: 20,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            item.voteAverage.toStringAsFixed(1),
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 15,
                            ),
                          ),
                          if (year.isNotEmpty) ...[
                            const SizedBox(width: 14),
                            Text(
                              year,
                              style: const TextStyle(
                                color: AppTheme.textSecondary,
                                fontSize: 15,
                              ),
                            ),
                          ],
                          const SizedBox(width: 14),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(5),
                            ),
                            child: Text(
                              item.isMovie ? 'HD MOVIE' : 'TV SERIES',
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Overview snippet
                      if (item.overview.isNotEmpty)
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 560),
                          child: Text(
                            item.overview,
                            style: Theme.of(context).textTheme.bodyMedium
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.8),
                                  height: 1.55,
                                  fontSize: 14.5,
                                ),
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      const SizedBox(height: 24),

                      // Desktop Action Buttons
                      Wrap(
                        spacing: 14,
                        runSpacing: 12,
                        children: [
                          ElevatedButton.icon(
                            onPressed: () => _openPlayer(item),
                            icon: const Icon(
                              Icons.play_arrow_rounded,
                              size: 24,
                            ),
                            label: const Text('Play Now'),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryAccent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 28,
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _openDetails(item),
                            icon: const Icon(
                              Icons.info_outline_rounded,
                              size: 20,
                            ),
                            label: const Text('More Info'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.08,
                              ),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.2),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 22,
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: _toggleHeroInList,
                            icon: Icon(
                              _currentHeroInList
                                  ? Icons.check_rounded
                                  : Icons.add_rounded,
                              size: 20,
                            ),
                            label: Text(
                              _currentHeroInList ? 'In My List' : 'My List',
                            ),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: _currentHeroInList
                                  ? AppTheme.primaryAccent
                                  : Colors.white,
                              backgroundColor: Colors.white.withValues(
                                alpha: 0.06,
                              ),
                              side: BorderSide(
                                color: _currentHeroInList
                                    ? AppTheme.primaryAccent
                                    : Colors.white.withValues(alpha: 0.2),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 20,
                                vertical: 16,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),

                const SizedBox(width: 24),

                // Bottom-right Featured Thumbnail Strip
                Flexible(
                  flex: 4,
                  child: Align(
                    alignment: Alignment.bottomRight,
                    child: Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      alignment: WrapAlignment.end,
                      children: List.generate(_featuredMovies.length, (index) {
                        final feat = _featuredMovies[index];
                        final isSelected = index == _currentHeroIndex;
                        return MouseRegion(
                          cursor: SystemMouseCursors.click,
                          child: GestureDetector(
                            onTap: () => _selectHero(index),
                            child: AnimatedContainer(
                              duration: const Duration(milliseconds: 200),
                              width: isSelected ? 104 : 84,
                              height: 58,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(8),
                                border: Border.all(
                                  color: isSelected
                                      ? AppTheme.primaryAccent
                                      : Colors.white.withValues(alpha: 0.2),
                                  width: isSelected ? 2.5 : 1,
                                ),
                                boxShadow: isSelected
                                    ? [
                                        BoxShadow(
                                          color: AppTheme.primaryAccent
                                              .withValues(alpha: 0.4),
                                          blurRadius: 12,
                                        ),
                                      ]
                                    : null,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Opacity(
                                  opacity: isSelected ? 1.0 : 0.65,
                                  child: feat.backdropPath != null
                                      ? Image.network(
                                          '${ApiConstants.tmdbImageBaseUrl}${feat.backdropPath}',
                                          fit: BoxFit.cover,
                                        )
                                      : Container(
                                          color: AppTheme.backgroundSecondary,
                                        ),
                                ),
                              ),
                            ),
                          ),
                        );
                      }),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGenreChipsBar(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Wrap(
        spacing: 10,
        runSpacing: 10,
        children: _quickGenres.map((genre) {
          return _GenreChip(
            label: genre.name,
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => PcGenreMoviesScreen(genre: genre),
                ),
              );
            },
          );
        }).toList(),
      ),
    );
  }
}

class _GenreChip extends StatefulWidget {
  final String label;
  final VoidCallback onTap;

  const _GenreChip({required this.label, required this.onTap});

  @override
  State<_GenreChip> createState() => _GenreChipState();
}

class _GenreChipState extends State<_GenreChip> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          decoration: BoxDecoration(
            color: _hovered
                ? AppTheme.primaryAccent
                : AppTheme.backgroundSecondary,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: _hovered
                  ? AppTheme.primaryAccent
                  : Colors.white.withValues(alpha: 0.08),
            ),
          ),
          child: Text(
            widget.label,
            style: TextStyle(
              color: _hovered
                  ? Colors.white
                  : Colors.white.withValues(alpha: 0.85),
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ),
    );
  }
}
