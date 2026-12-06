import 'package:flutter/material.dart';
import '../models/media_item.dart';
import '../models/watch_history_item.dart';
import '../models/cast_member.dart';
import '../core/constants.dart';
import '../core/theme.dart';
import '../services/tmdb_service.dart';
import '../services/watch_history_service.dart';
import '../services/my_list_service.dart';
import '../widgets/primary_button.dart';
import '../widgets/movie_poster_card.dart';
import '../widgets/shimmer_loading.dart';
import 'player_screen.dart';

class MovieDetailsScreen extends StatefulWidget {
  final MediaItem item;

  const MovieDetailsScreen({required this.item, super.key});

  @override
  State<MovieDetailsScreen> createState() => _MovieDetailsScreenState();
}

class _MovieDetailsScreenState extends State<MovieDetailsScreen> {
  final TmdbService _tmdbService = TmdbService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();
  List<CastMember> _cast = [];
  List<CastMember> _directors = [];
  List<MediaItem> _similar = [];
  int _runtime = 0;
  // Items from watch history have no storyline saved; fetched if missing.
  late String _overview = widget.item.overview;
  bool _isLoadingDetails = true;
  int _lastSeason = 1;
  int _lastEpisode = 1;

  /// True once this title is in watch history: the button then continues it.
  bool _hasHistory = false;

  /// Where the last-watched episode (or the movie) stopped, if worth resuming.
  int? _resumeSeconds;

  // Reviews
  List<Map<String, dynamic>> _reviews = [];
  bool _showReviews = false; // false = Storyline, true = Reviews

  // TV show season/episode data
  List<Map<String, dynamic>> _seasons = [];
  List<Map<String, dynamic>> _episodes = [];
  int _selectedSeason = 1;
  bool _isLoadingEpisodes = false;

  // My List
  final MyListService _myListService = MyListService();
  bool _isInMyList = false;

  @override
  void initState() {
    super.initState();
    _fetchDetails();
    _checkMyList();
    // Seasons must wait for watch progress so the picker opens on the
    // season you were last watching.
    _loadWatchProgress().then((_) {
      if (!widget.item.isMovie && mounted) _fetchSeasons();
    });
  }

  /// Shows this device's saved progress, then updates it in the background
  /// with the newest from the cloud, so Continue matches what you watched
  /// elsewhere. Completes without waiting for the network.
  Future<void> _loadWatchProgress() async {
    _applyProgress(
      await _watchHistoryService.getHistoryEntry(
        widget.item.id,
        isMovie: widget.item.isMovie,
      ),
    );
    _watchHistoryService
        .refreshEntryFromCloud(widget.item.id, isMovie: widget.item.isMovie)
        .then(_applyProgress);
  }

  void _applyProgress(WatchHistoryItem? entry) {
    if (entry == null || !mounted) return;
    setState(() {
      _hasHistory = true;
      _lastSeason = entry.season;
      _lastEpisode = entry.episode;
      _resumeSeconds = entry.resumePositionFor(
        season: entry.season,
        episode: entry.episode,
      );
    });
  }

  String get _watchButtonLabel {
    final episode = widget.item.isMovie ? '' : ' S$_lastSeason E$_lastEpisode';
    final resume = _resumeSeconds;
    if (resume != null) return 'Continue$episode · ${_formatTime(resume)}';
    return widget.item.isMovie ? 'Watch Now' : 'Watch$episode';
  }

  static String _formatTime(int seconds) {
    final h = seconds ~/ 3600;
    final m = (seconds % 3600) ~/ 60;
    final s = (seconds % 60).toString().padLeft(2, '0');
    return h > 0 ? '$h:${m.toString().padLeft(2, '0')}:$s' : '$m:$s';
  }

  Future<void> _checkMyList() async {
    final inList = await _myListService.isInList(
      widget.item.id,
      isMovie: widget.item.isMovie,
    );
    if (mounted) setState(() => _isInMyList = inList);
  }

  Future<void> _toggleMyList() async {
    final added = await _myListService.toggleItem(widget.item);
    if (mounted) {
      setState(() => _isInMyList = added);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(added ? 'Added to My List' : 'Removed from My List'),
          duration: const Duration(seconds: 1),
          backgroundColor: AppTheme.backgroundSecondary,
        ),
      );
    }
  }

  Future<void> _fetchSeasons() async {
    try {
      final tvDetails = await _tmdbService.getTvDetails(widget.item.id);
      final seasons = tvDetails['seasons'] as List<Map<String, dynamic>>;
      if (mounted && seasons.isNotEmpty) {
        // The dropdown crashes if its value isn't one of the seasons.
        final hasLastSeason = seasons.any(
          (s) => s['season_number'] == _lastSeason,
        );
        setState(() {
          _seasons = seasons;
          _selectedSeason = hasLastSeason
              ? _lastSeason
              : seasons.first['season_number'] as int;
        });
        _fetchEpisodes(_selectedSeason);
      }
    } catch (e) {
      debugPrint('Error fetching seasons: $e');
    }
  }

  Future<void> _fetchEpisodes(int seasonNumber) async {
    setState(() => _isLoadingEpisodes = true);
    try {
      final episodes = await _tmdbService.getSeasonEpisodes(
        widget.item.id,
        seasonNumber,
      );
      // Ignore a slow response if the user already picked another season.
      if (mounted && seasonNumber == _selectedSeason) {
        setState(() {
          _episodes = episodes;
          _isLoadingEpisodes = false;
        });
      }
    } catch (e) {
      debugPrint('Error fetching episodes: $e');
      if (mounted) setState(() => _isLoadingEpisodes = false);
    }
  }

  Future<void> _fetchDetails() async {
    try {
      final results = await Future.wait([
        _tmdbService.getCredits(widget.item.id, isMovie: widget.item.isMovie),
        _tmdbService.getSimilar(widget.item.id, isMovie: widget.item.isMovie),
        _tmdbService.getDetails(widget.item.id, isMovie: widget.item.isMovie),
        _tmdbService.getReviews(widget.item.id, isMovie: widget.item.isMovie),
      ]);
      if (!mounted) return;

      setState(() {
        final credits = results[0] as Map<String, dynamic>;
        _cast = credits['cast'] as List<CastMember>;
        _directors = credits['directors'] as List<CastMember>;
        _similar = results[1] as List<MediaItem>;
        final details = results[2] as ({int runtime, String overview});
        _runtime = details.runtime;
        if (_overview.isEmpty) _overview = details.overview;
        _reviews = results[3] as List<Map<String, dynamic>>;
        _isLoadingDetails = false;
      });
    } catch (e) {
      debugPrint('Error fetching details: $e');
      if (mounted) setState(() => _isLoadingDetails = false);
    }
  }

  String _formatRuntime(int minutes) {
    if (minutes <= 0) return '';
    final h = minutes ~/ 60;
    final m = minutes % 60;
    if (h > 0 && m > 0) return '${h}h ${m}m';
    if (h > 0) return '${h}h';
    return '${m}m';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          CustomScrollView(
            slivers: [
              _buildHeroBackdrop(context),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(
                    left: 20.0,
                    right: 20.0,
                    bottom: 100.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const SizedBox(height: 16),
                      _buildFloatingMetadataBar(context),
                      const SizedBox(height: 32),

                      // Title
                      Text(
                        widget.item.title,
                        style: Theme.of(context).textTheme.displaySmall,
                      ),

                      // Director
                      if (_directors.isNotEmpty) ...[
                        const SizedBox(height: 8),
                        Text(
                          'Directed by ${_directors.map((d) => d.name).join(', ')}',
                          style: Theme.of(context).textTheme.bodyMedium
                              ?.copyWith(color: AppTheme.primaryAccent),
                        ),
                      ],

                      const SizedBox(height: 24),

                      // Storyline & Reviews Tabs
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => setState(() => _showReviews = false),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Storyline',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: !_showReviews
                                            ? AppTheme.primaryAccent
                                            : AppTheme.textSecondary,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  height: 2,
                                  width: !_showReviews ? 40 : 0,
                                  color: AppTheme.primaryAccent,
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 32),
                          GestureDetector(
                            onTap: () => setState(() => _showReviews = true),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Reviews',
                                  style: Theme.of(context).textTheme.titleLarge
                                      ?.copyWith(
                                        color: _showReviews
                                            ? AppTheme.primaryAccent
                                            : AppTheme.textSecondary,
                                      ),
                                ),
                                const SizedBox(height: 4),
                                AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  height: 2,
                                  width: _showReviews ? 40 : 0,
                                  color: AppTheme.primaryAccent,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 24),

                      // Content based on selected tab
                      if (!_showReviews)
                        // Storyline
                        Text(
                          _overview,
                          style: Theme.of(
                            context,
                          ).textTheme.bodyMedium?.copyWith(height: 1.6),
                        )
                      else
                        // Reviews
                        _buildReviewsList(),

                      // Season/Episode Selector for TV Shows
                      if (!widget.item.isMovie && _seasons.isNotEmpty) ...[
                        const SizedBox(height: 32),
                        _buildSeasonEpisodeSelector(),
                      ],

                      // Cast Section
                      if (_cast.isNotEmpty) ...[
                        const SizedBox(height: 32),
                        Text(
                          'Cast',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        _buildCastList(),
                      ],

                      // Similar Section
                      if (_similar.isNotEmpty) ...[
                        const SizedBox(height: 32),
                        Text(
                          'Similar',
                          style: Theme.of(context).textTheme.headlineSmall,
                        ),
                        const SizedBox(height: 16),
                        _buildSimilarList(),
                      ],
                    ],
                  ),
                ),
              ),
            ],
          ),

          // Fixed Bottom CTA
          Positioned(
            left: 0,
            right: 0,
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    AppTheme.backgroundMain,
                    AppTheme.backgroundMain.withValues(alpha: 0.0),
                  ],
                  stops: const [0.6, 1.0],
                ),
              ),
              child: Row(
                children: [
                  // Add to List button
                  Container(
                    height: 48,
                    width: 48,
                    margin: const EdgeInsets.only(right: 12),
                    child: IconButton(
                      onPressed: _toggleMyList,
                      icon: Icon(
                        _isInMyList ? Icons.bookmark : Icons.bookmark_border,
                        color: _isInMyList
                            ? AppTheme.primaryAccent
                            : AppTheme.textPrimary,
                      ),
                      style: IconButton.styleFrom(
                        backgroundColor: AppTheme.backgroundSecondary,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                    ),
                  ),
                  // Watch Now button
                  Expanded(
                    child: PrimaryButton(
                      label: _watchButtonLabel,
                      icon: Icons.play_arrow,
                      onPressed: () {
                        Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => PlayerScreen(
                              tmdbId: widget.item.id,
                              isMovie: widget.item.isMovie,
                              season: _lastSeason,
                              episode: _lastEpisode,
                              mediaItem: widget.item,
                              resumeLatestEpisode: _hasHistory,
                            ),
                          ),
                        ).then((_) => _loadWatchProgress());
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Top Back Button
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 16,
            child: CircleAvatar(
              backgroundColor: AppTheme.backgroundMain.withValues(alpha: 0.5),
              child: IconButton(
                icon: const Icon(Icons.arrow_back, color: AppTheme.textPrimary),
                onPressed: () => Navigator.pop(context),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBackdrop(BuildContext context) {
    return SliverAppBar(
      expandedHeight: 400.0,
      floating: false,
      pinned: false,
      automaticallyImplyLeading: false,
      backgroundColor: Colors.transparent,
      flexibleSpace: FlexibleSpaceBar(
        background: Stack(
          fit: StackFit.expand,
          children: [
            widget.item.backdropPath != null
                ? Image.network(
                    '${ApiConstants.tmdbBackdropUrl}${widget.item.backdropPath}',
                    fit: BoxFit.cover,
                  )
                : Container(color: AppTheme.backgroundSecondary),
            Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.bottomCenter,
                  end: Alignment.topCenter,
                  colors: [
                    AppTheme.backgroundMain,
                    Colors.black.withValues(alpha: 0.4),
                    Colors.transparent,
                  ],
                  stops: const [0.0, 0.3, 1.0],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFloatingMetadataBar(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
      children: [
        Row(
          children: [
            const Icon(Icons.star, color: AppTheme.textHighlight, size: 20),
            const SizedBox(width: 8),
            Text(
              '${widget.item.voteAverage.toStringAsFixed(1)} Rating',
              style: Theme.of(context).textTheme.bodyMedium,
            ),
          ],
        ),
        Container(
          width: 4,
          height: 4,
          decoration: const BoxDecoration(
            color: AppTheme.textSecondary,
            shape: BoxShape.circle,
          ),
        ),
        Text(
          widget.item.releaseDate.isNotEmpty
              ? widget.item.releaseDate.split('-').first
              : 'Unknown',
          style: Theme.of(context).textTheme.bodyMedium,
        ),
        Container(
          width: 4,
          height: 4,
          decoration: const BoxDecoration(
            color: AppTheme.textSecondary,
            shape: BoxShape.circle,
          ),
        ),
        _isLoadingDetails
            ? const ShimmerEffect(
                child: ShimmerBox(width: 48, height: 14, borderRadius: 6),
              )
            : Text(
                _runtime > 0 ? _formatRuntime(_runtime) : 'N/A',
                style: Theme.of(context).textTheme.bodyMedium,
              ),
      ],
    );
  }

  Widget _buildCastList() {
    return SizedBox(
      height: 140,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _cast.length,
        itemBuilder: (context, index) {
          final actor = _cast[index];
          return Container(
            width: 85,
            margin: const EdgeInsets.only(right: 16),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: AppTheme.backgroundSecondary,
                  backgroundImage: actor.profilePath != null
                      ? NetworkImage(
                          '${ApiConstants.tmdbImageBaseUrl}${actor.profilePath}',
                        )
                      : null,
                  child: actor.profilePath == null
                      ? const Icon(
                          Icons.person,
                          color: AppTheme.textSecondary,
                          size: 28,
                        )
                      : null,
                ),
                const SizedBox(height: 8),
                Text(
                  actor.name,
                  style: Theme.of(
                    context,
                  ).textTheme.bodySmall?.copyWith(fontWeight: FontWeight.w600),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.center,
                ),
                if (actor.character.isNotEmpty)
                  Text(
                    actor.character,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: AppTheme.textSecondary,
                      fontSize: 10,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildSimilarList() {
    return SizedBox(
      height: 220,
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        itemCount: _similar.length,
        itemBuilder: (context, index) {
          return MoviePosterCard(item: _similar[index], showMetadata: true);
        },
      ),
    );
  }

  // ============================================================
  // SEASON/EPISODE SELECTOR
  // ============================================================
  Widget _buildSeasonEpisodeSelector() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Section header with season dropdown
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text('Episodes', style: Theme.of(context).textTheme.headlineSmall),
            // Season dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.backgroundSecondary,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppTheme.primaryAccent.withValues(alpha: 0.3),
                ),
              ),
              child: DropdownButton<int>(
                value: _selectedSeason,
                dropdownColor: AppTheme.backgroundSecondary,
                underline: const SizedBox(),
                isDense: true,
                style: Theme.of(
                  context,
                ).textTheme.bodyMedium?.copyWith(color: AppTheme.textPrimary),
                icon: const Icon(
                  Icons.keyboard_arrow_down,
                  color: AppTheme.primaryAccent,
                  size: 20,
                ),
                items: _seasons.map((season) {
                  final num = season['season_number'] as int;
                  return DropdownMenuItem<int>(
                    value: num,
                    child: Text('Season $num'),
                  );
                }).toList(),
                onChanged: (value) {
                  if (value != null && value != _selectedSeason) {
                    setState(() => _selectedSeason = value);
                    _fetchEpisodes(value);
                  }
                },
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Episode list
        if (_isLoadingEpisodes)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: EpisodesShimmer(itemCount: 3),
          )
        else
          ..._episodes.map((ep) => _buildEpisodeCard(ep)),
      ],
    );
  }

  Widget _buildEpisodeCard(Map<String, dynamic> episode) {
    final epNum = episode['episode_number'] as int;
    final name = episode['name'] as String;
    final overview = episode['overview'] as String;
    final stillPath = episode['still_path'];
    final runtime = episode['runtime'] as int;
    final isCurrentEpisode =
        _selectedSeason == _lastSeason && epNum == _lastEpisode;

    return GestureDetector(
      onTap: () {
        setState(() {
          _lastSeason = _selectedSeason;
          _lastEpisode = epNum;
        });
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => PlayerScreen(
              tmdbId: widget.item.id,
              isMovie: false,
              season: _selectedSeason,
              episode: epNum,
              mediaItem: widget.item,
            ),
          ),
        ).then((_) => _loadWatchProgress());
      },
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(
          color: isCurrentEpisode
              ? AppTheme.primaryAccent.withValues(alpha: 0.15)
              : AppTheme.backgroundSecondary,
          borderRadius: BorderRadius.circular(12),
          border: isCurrentEpisode
              ? Border.all(color: AppTheme.primaryAccent.withValues(alpha: 0.4))
              : null,
        ),
        child: Row(
          children: [
            // Episode thumbnail
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: SizedBox(
                width: 130,
                height: 75,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    stillPath != null
                        ? Image.network(
                            '${ApiConstants.tmdbImageBaseUrl}$stillPath',
                            fit: BoxFit.cover,
                            errorBuilder: (_, _, _) => Container(
                              color: AppTheme.backgroundMain,
                              child: const Icon(
                                Icons.movie,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                          )
                        : Container(
                            color: AppTheme.backgroundMain,
                            child: const Icon(
                              Icons.movie,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                    // Play overlay
                    Center(
                      child: Container(
                        width: 32,
                        height: 32,
                        decoration: BoxDecoration(
                          color: AppTheme.primaryAccent.withValues(alpha: 0.8),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.play_arrow,
                          color: AppTheme.textPrimary,
                          size: 18,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(width: 12),
            // Episode info
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        'E$epNum',
                        style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: AppTheme.primaryAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      if (runtime > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '${runtime}m',
                          style: Theme.of(context).textTheme.bodySmall
                              ?.copyWith(color: AppTheme.textSecondary),
                        ),
                      ],
                      if (isCurrentEpisode) ...[
                        const Spacer(),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.primaryAccent,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Last Watched',
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(
                                  color: AppTheme.textPrimary,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    name,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (overview.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text(
                      overview,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: AppTheme.textSecondary,
                        height: 1.3,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ============================================================
  // REVIEWS
  // ============================================================
  Widget _buildReviewsList() {
    if (_isLoadingDetails) {
      return const DetailsSectionShimmer(compact: true);
    }

    if (_reviews.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: AppTheme.backgroundSecondary,
          borderRadius: BorderRadius.circular(12),
        ),
        child: Center(
          child: Text(
            'No reviews yet',
            style: Theme.of(
              context,
            ).textTheme.bodyMedium?.copyWith(color: AppTheme.textSecondary),
          ),
        ),
      );
    }

    return Column(
      children: _reviews.map((review) => _buildReviewCard(review)).toList(),
    );
  }

  Widget _buildReviewCard(Map<String, dynamic> review) {
    final author = review['author'] as String;
    final rating = review['rating'];
    final content = review['content'] as String;
    final createdAt = review['created_at'] as String;
    final avatarPath = review['avatar_path'];

    // Format date
    String formattedDate = '';
    if (createdAt.isNotEmpty) {
      try {
        final date = DateTime.parse(createdAt);
        formattedDate = '${date.day}/${date.month}/${date.year}';
      } catch (_) {}
    }

    // Build avatar URL
    String? avatarUrl;
    if (avatarPath != null && avatarPath.isNotEmpty) {
      if (avatarPath.startsWith('/http')) {
        avatarUrl = avatarPath.substring(1);
      } else {
        avatarUrl = '${ApiConstants.tmdbImageBaseUrl}$avatarPath';
      }
    }

    return Container(
      margin: const EdgeInsets.only(bottom: 16),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppTheme.backgroundSecondary,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Author row
          Row(
            children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: AppTheme.primaryAccent.withValues(alpha: 0.2),
                backgroundImage: avatarUrl != null
                    ? NetworkImage(avatarUrl)
                    : null,
                child: avatarUrl == null
                    ? Text(
                        author.isNotEmpty ? author[0].toUpperCase() : '?',
                        style: const TextStyle(
                          color: AppTheme.primaryAccent,
                          fontWeight: FontWeight.bold,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      author,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (formattedDate.isNotEmpty)
                      Text(
                        formattedDate,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textSecondary,
                          fontSize: 11,
                        ),
                      ),
                  ],
                ),
              ),
              // Rating
              if (rating != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppTheme.primaryAccent.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.star,
                        color: AppTheme.textHighlight,
                        size: 14,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${(rating as num).toStringAsFixed(0)}/10',
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: AppTheme.textPrimary,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          const SizedBox(height: 12),
          // Review content
          Text(
            content,
            style: Theme.of(context).textTheme.bodyMedium?.copyWith(
              color: AppTheme.textSecondary,
              height: 1.5,
            ),
            maxLines: 5,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
