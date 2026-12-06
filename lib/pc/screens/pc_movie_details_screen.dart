import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/constants.dart';
import '../../core/theme.dart';
import '../../models/cast_member.dart';
import '../../models/media_item.dart';
import '../../services/my_list_service.dart';
import '../../services/tmdb_service.dart';
import '../../services/watch_history_service.dart';
import '../../widgets/poster_image.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_horizontal_carousel.dart';
import '../widgets/pc_media_card.dart';
import 'pc_player_screen.dart';

class PcMovieDetailsScreen extends StatefulWidget {
  final MediaItem item;

  const PcMovieDetailsScreen({required this.item, super.key});

  @override
  State<PcMovieDetailsScreen> createState() => _PcMovieDetailsScreenState();
}

class _PcMovieDetailsScreenState extends State<PcMovieDetailsScreen> {
  final TmdbService _tmdbService = TmdbService();
  final WatchHistoryService _watchHistoryService = WatchHistoryService();
  final MyListService _myListService = MyListService();
  final ScrollController _scrollController = ScrollController();
  bool _showStickyBar = false;

  List<CastMember> _cast = [];
  List<CastMember> _directors = [];
  List<MediaItem> _similar = [];
  List<Map<String, dynamic>> _reviews = [];
  int _runtime = 0;
  late String _overview = widget.item.overview;
  bool _isLoadingDetails = true;
  bool _isInMyList = false;

  int _lastSeason = 1;
  int _lastEpisode = 1;
  List<Map<String, dynamic>> _seasons = [];
  List<Map<String, dynamic>> _episodes = [];
  int _selectedSeason = 1;
  bool _isLoadingEpisodes = false;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _fetchDetails();
    _checkMyList();
    _loadWatchProgress().then((_) {
      if (!widget.item.isMovie && mounted) _fetchSeasons();
    });
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    final shouldShow = _scrollController.offset > 160;
    if (shouldShow != _showStickyBar) {
      setState(() => _showStickyBar = shouldShow);
    }
  }

  Future<void> _loadWatchProgress() async {
    if (!widget.item.isMovie) {
      final entry = await _watchHistoryService.getHistoryEntry(
        widget.item.id,
        isMovie: false,
      );
      if (entry != null && mounted) {
        setState(() {
          _lastSeason = entry.season;
          _lastEpisode = entry.episode;
        });
      }
    }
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
        final hasLastSeason =
            seasons.any((s) => s['season_number'] == _lastSeason);
        setState(() {
          _seasons = seasons;
          _selectedSeason = hasLastSeason
              ? _lastSeason
              : seasons.first['season_number'] as int;
        });
        _fetchEpisodes(_selectedSeason);
      }
    } catch (e) {
      debugPrint('PC Details seasons error: $e');
    }
  }

  Future<void> _fetchEpisodes(int seasonNumber) async {
    setState(() => _isLoadingEpisodes = true);
    try {
      final episodes = await _tmdbService.getSeasonEpisodes(
        widget.item.id,
        seasonNumber,
      );
      if (mounted && seasonNumber == _selectedSeason) {
        setState(() {
          _episodes = episodes;
          _isLoadingEpisodes = false;
        });
      }
    } catch (e) {
      debugPrint('PC Details episodes error: $e');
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
      debugPrint('PC Details fetch error: $e');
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

  void _play({int? season, int? episode}) {
    final s = season ?? _lastSeason;
    final e = episode ?? _lastEpisode;
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => PcPlayerScreen(
          tmdbId: widget.item.id,
          isMovie: widget.item.isMovie,
          season: s,
          episode: e,
          mediaItem: widget.item,
        ),
      ),
    ).then((_) => _loadWatchProgress());
  }

  @override
  Widget build(BuildContext context) {
    final year = widget.item.releaseDate.isNotEmpty
        ? widget.item.releaseDate.split('-').first
        : '';

    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppTheme.backgroundMain,
          body: Stack(
            children: [
              SingleChildScrollView(
                controller: _scrollController,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // ===== HERO BACKDROP + TWO-COLUMN SUMMARY =====
                    _buildHeroHeader(context, year),

                    // ===== MAIN TWO-COLUMN CONTENT =====
                    Padding(
                      padding: const EdgeInsets.fromLTRB(48, 32, 48, 24),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Left Primary Column (Episodes + Reviews)
                          Expanded(
                            flex: 7,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                if (!widget.item.isMovie &&
                                    _seasons.isNotEmpty) ...[
                                  _buildEpisodesSection(context),
                                  const SizedBox(height: 36),
                                ],
                                _buildReviewsSection(context),
                              ],
                            ),
                          ),

                          const SizedBox(width: 40),

                          // Right Sidebar Column (Cast)
                          Expanded(
                            flex: 3,
                            child: _buildCastSidebar(context),
                          ),
                        ],
                      ),
                    ),

                    // ===== SIMILAR TITLES =====
                    if (_similar.isNotEmpty) ...[
                      const SizedBox(height: 16),
                      PcHorizontalCarousel(
                        title: 'More Like This',
                        height: 320,
                        padding: const EdgeInsets.symmetric(horizontal: 48),
                        itemCount: _similar.length,
                        itemBuilder: (context, index) =>
                            PcMediaCard(item: _similar[index]),
                      ),
                    ],
                    const SizedBox(height: 56),
                  ],
                ),
              ),

              // ===== PERSISTENT TOP BACK BAR =====
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding: const EdgeInsets.fromLTRB(48, 16, 48, 16),
                  decoration: BoxDecoration(
                    color: _showStickyBar
                        ? const Color(0xFF12121A).withValues(alpha: 0.94)
                        : Colors.transparent,
                    border: Border(
                      bottom: BorderSide(
                        color: _showStickyBar
                            ? Colors.white.withValues(alpha: 0.08)
                            : Colors.transparent,
                      ),
                    ),
                  ),
                  child: Row(
                    children: [
                      MouseRegion(
                        cursor: SystemMouseCursors.click,
                        child: TextButton.icon(
                          onPressed: () => Navigator.pop(context),
                          icon: const Icon(Icons.arrow_back_rounded, size: 20),
                          label: const Text('Back'),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.white,
                            backgroundColor: _showStickyBar
                                ? AppTheme.backgroundSecondary
                                : Colors.black.withValues(alpha: 0.5),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                              side: BorderSide(
                                color: Colors.white.withValues(alpha: 0.14),
                              ),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: AnimatedOpacity(
                          opacity: _showStickyBar ? 1.0 : 0.0,
                          duration: const Duration(milliseconds: 180),
                          child: IgnorePointer(
                            ignoring: !_showStickyBar,
                            child: Text(
                              widget.item.title,
                              style: Theme.of(context)
                                  .textTheme
                                  .titleLarge
                                  ?.copyWith(fontWeight: FontWeight.bold),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ),
                      ),
                      AnimatedOpacity(
                        opacity: _showStickyBar ? 1.0 : 0.0,
                        duration: const Duration(milliseconds: 180),
                        child: IgnorePointer(
                          ignoring: !_showStickyBar,
                          child: ElevatedButton.icon(
                            onPressed: () => _play(),
                            icon:
                                const Icon(Icons.play_arrow_rounded, size: 19),
                            label: Text(
                              widget.item.isMovie
                                  ? 'Watch Now'
                                  : 'Watch S$_lastSeason E$_lastEpisode',
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppTheme.primaryAccent,
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 18,
                                vertical: 10,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(10),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeroHeader(BuildContext context, String year) {
    return Stack(
      children: [
        // Backdrop image
        Positioned.fill(
          child: widget.item.backdropPath != null
              ? Image.network(
                  '${ApiConstants.tmdbBackdropUrl}${widget.item.backdropPath}',
                  fit: BoxFit.cover,
                )
              : Container(color: AppTheme.backgroundSecondary),
        ),

        // Left-to-right scrim
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.centerLeft,
                end: Alignment.centerRight,
                colors: [
                  AppTheme.backgroundMain.withValues(alpha: 0.96),
                  AppTheme.backgroundMain.withValues(alpha: 0.78),
                  AppTheme.backgroundMain.withValues(alpha: 0.35),
                ],
                stops: const [0.0, 0.55, 1.0],
              ),
            ),
          ),
        ),

        // Bottom fade into scaffold background
        Positioned.fill(
          child: Container(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.bottomCenter,
                end: Alignment.topCenter,
                colors: [
                  AppTheme.backgroundMain,
                  AppTheme.backgroundMain.withValues(alpha: 0.2),
                  Colors.transparent,
                ],
                stops: const [0.0, 0.35, 0.75],
              ),
            ),
          ),
        ),

        // Foreground content (top padding leaves room for persistent Back bar)
        Padding(
          padding: const EdgeInsets.fromLTRB(48, 84, 48, 36),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Poster + Details Row
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Poster Card
                  Container(
                    width: 220,
                    height: 330,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(16),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withValues(alpha: 0.6),
                          blurRadius: 28,
                          offset: const Offset(0, 12),
                        ),
                      ],
                      border: Border.all(
                        color: Colors.white.withValues(alpha: 0.14),
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(15),
                      child: PosterImage(widget.item.posterPath),
                    ),
                  ),

                  const SizedBox(width: 36),

                  // Metadata + Storyline + Actions
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SizedBox(height: 6),
                        Text(
                          widget.item.title,
                          style: Theme.of(context)
                              .textTheme
                              .displayLarge
                              ?.copyWith(
                                fontSize: 38,
                                fontWeight: FontWeight.bold,
                                height: 1.15,
                              ),
                        ),

                        if (_directors.isNotEmpty) ...[
                          const SizedBox(height: 8),
                          Text(
                            'Directed by ${_directors.map((d) => d.name).join(', ')}',
                            style: Theme.of(context)
                                .textTheme
                                .bodyMedium
                                ?.copyWith(
                                  color: AppTheme.primaryAccent,
                                  fontWeight: FontWeight.w600,
                                ),
                          ),
                        ],

                        const SizedBox(height: 16),

                        // Metadata pills
                        Wrap(
                          spacing: 12,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          children: [
                            _MetaPill(
                              icon: Icons.star_rounded,
                              iconColor: AppTheme.textHighlight,
                              label:
                                  '${widget.item.voteAverage.toStringAsFixed(1)} / 10',
                            ),
                            if (year.isNotEmpty)
                              _MetaPill(
                                icon: Icons.calendar_today_rounded,
                                label: year,
                              ),
                            if (!_isLoadingDetails && _runtime > 0)
                              _MetaPill(
                                icon: Icons.schedule_rounded,
                                label: _formatRuntime(_runtime),
                              ),
                            _MetaPill(
                              label: widget.item.isMovie ? 'Movie' : 'TV Series',
                            ),
                            if (!widget.item.isMovie && _seasons.isNotEmpty)
                              _MetaPill(
                                label:
                                    '${_seasons.length} Season${_seasons.length > 1 ? 's' : ''}',
                              ),
                          ],
                        ),

                        const SizedBox(height: 22),

                        // Storyline
                        ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 740),
                          child: Text(
                            _overview.isNotEmpty
                                ? _overview
                                : 'No storyline available.',
                            style: Theme.of(context)
                                .textTheme
                                .bodyLarge
                                ?.copyWith(
                                  color: Colors.white.withValues(alpha: 0.85),
                                  height: 1.65,
                                  fontSize: 15,
                                ),
                          ),
                        ),

                        const SizedBox(height: 28),

                        // Action Buttons
                        Wrap(
                          spacing: 14,
                          runSpacing: 12,
                          children: [
                            ElevatedButton.icon(
                              onPressed: () => _play(),
                              icon: const Icon(
                                Icons.play_arrow_rounded,
                                size: 24,
                              ),
                              label: Text(
                                widget.item.isMovie
                                    ? 'Watch Now'
                                    : 'Watch S$_lastSeason E$_lastEpisode',
                              ),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppTheme.primaryAccent,
                                foregroundColor: Colors.white,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 30,
                                  vertical: 16,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12),
                                ),
                              ),
                            ),
                            OutlinedButton.icon(
                              onPressed: _toggleMyList,
                              icon: Icon(
                                _isInMyList
                                    ? Icons.bookmark_rounded
                                    : Icons.bookmark_border_rounded,
                                size: 20,
                              ),
                              label: Text(
                                _isInMyList ? 'Saved in My List' : 'Add to My List',
                              ),
                              style: OutlinedButton.styleFrom(
                                foregroundColor: _isInMyList
                                    ? AppTheme.primaryAccent
                                    : Colors.white,
                                backgroundColor:
                                    Colors.white.withValues(alpha: 0.06),
                                side: BorderSide(
                                  color: _isInMyList
                                      ? AppTheme.primaryAccent
                                      : Colors.white.withValues(alpha: 0.22),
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
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildEpisodesSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              'Episodes',
              style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
            ),
            const Spacer(),
            // Season dropdown
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
              decoration: BoxDecoration(
                color: AppTheme.backgroundSecondary,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppTheme.primaryAccent.withValues(alpha: 0.4),
                ),
              ),
              child: DropdownButton<int>(
                value: _selectedSeason,
                dropdownColor: AppTheme.backgroundSecondary,
                underline: const SizedBox(),
                isDense: true,
                style: const TextStyle(color: Colors.white, fontSize: 14),
                icon: const Icon(
                  Icons.keyboard_arrow_down_rounded,
                  color: AppTheme.primaryAccent,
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
        if (_isLoadingEpisodes)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: EpisodesShimmer(itemCount: 4),
          )
        else
          ..._episodes.map((ep) => _buildEpisodeRow(context, ep)),
      ],
    );
  }

  Widget _buildEpisodeRow(BuildContext context, Map<String, dynamic> episode) {
    final epNum = episode['episode_number'] as int;
    final name = episode['name'] as String;
    final overview = episode['overview'] as String;
    final stillPath = episode['still_path'];
    final runtime = episode['runtime'] as int;
    final isCurrent = _selectedSeason == _lastSeason && epNum == _lastEpisode;

    return _HoverableEpisodeRow(
      epNum: epNum,
      name: name,
      overview: overview,
      stillPath: stillPath,
      runtime: runtime,
      isCurrent: isCurrent,
      onTap: () {
        setState(() {
          _lastSeason = _selectedSeason;
          _lastEpisode = epNum;
        });
        _play(season: _selectedSeason, episode: epNum);
      },
    );
  }

  Widget _buildReviewsSection(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Reviews (${_reviews.length})',
          style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
        ),
        const SizedBox(height: 16),
        if (_isLoadingDetails)
          const DetailsSectionShimmer(compact: true)
        else if (_reviews.isEmpty)
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: AppTheme.backgroundSecondary,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.06)),
            ),
            child: const Text(
              'No user reviews yet.',
              style: TextStyle(color: AppTheme.textSecondary),
            ),
          )
        else
          ..._reviews.take(6).map((review) {
            final author = review['author'] as String? ?? 'Anonymous';
            final content = review['content'] as String? ?? '';
            final rating = review['rating'];
            return Container(
              width: double.infinity,
              margin: const EdgeInsets.only(bottom: 14),
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: AppTheme.backgroundSecondary,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: Colors.white.withValues(alpha: 0.07),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 16,
                        backgroundColor:
                            AppTheme.primaryAccent.withValues(alpha: 0.25),
                        child: Text(
                          author.isNotEmpty ? author[0].toUpperCase() : '?',
                          style: const TextStyle(
                            color: AppTheme.primaryAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          author,
                          style: const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 14,
                          ),
                        ),
                      ),
                      if (rating != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: AppTheme.textHighlight.withValues(alpha: 0.14),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.star_rounded,
                                color: AppTheme.textHighlight,
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '$rating/10',
                                style: const TextStyle(
                                  color: AppTheme.textHighlight,
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    content,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 13.5,
                      height: 1.55,
                    ),
                    maxLines: 5,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            );
          }),
      ],
    );
  }

  Widget _buildCastSidebar(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: AppTheme.backgroundSecondary,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: Colors.white.withValues(alpha: 0.07)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Top Cast',
            style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.bold,
                ),
          ),
          const SizedBox(height: 16),
          if (_cast.isEmpty)
            const Text(
              'Cast information unavailable.',
              style: TextStyle(color: AppTheme.textSecondary),
            )
          else
            ..._cast.take(10).map(
                  (actor) => Padding(
                    padding: const EdgeInsets.only(bottom: 14),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 22,
                          backgroundColor: AppTheme.backgroundMain,
                          backgroundImage: actor.profilePath != null
                              ? NetworkImage(
                                  '${ApiConstants.tmdbImageBaseUrl}${actor.profilePath}',
                                )
                              : null,
                          child: actor.profilePath == null
                              ? const Icon(
                                  Icons.person_rounded,
                                  color: AppTheme.textSecondary,
                                  size: 20,
                                )
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                actor.name,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              if (actor.character.isNotEmpty)
                                Text(
                                  actor.character,
                                  style: const TextStyle(
                                    color: AppTheme.textSecondary,
                                    fontSize: 12,
                                  ),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  final IconData? icon;
  final Color? iconColor;
  final String label;

  const _MetaPill({this.icon, this.iconColor, required this.label});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.white.withValues(alpha: 0.12)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 15, color: iconColor ?? Colors.white70),
            const SizedBox(width: 6),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 13,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _HoverableEpisodeRow extends StatefulWidget {
  final int epNum;
  final String name;
  final String overview;
  final dynamic stillPath;
  final int runtime;
  final bool isCurrent;
  final VoidCallback onTap;

  const _HoverableEpisodeRow({
    required this.epNum,
    required this.name,
    required this.overview,
    required this.stillPath,
    required this.runtime,
    required this.isCurrent,
    required this.onTap,
  });

  @override
  State<_HoverableEpisodeRow> createState() => _HoverableEpisodeRowState();
}

class _HoverableEpisodeRowState extends State<_HoverableEpisodeRow> {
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
          duration: const Duration(milliseconds: 160),
          margin: const EdgeInsets.only(bottom: 12),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: widget.isCurrent
                ? AppTheme.primaryAccent.withValues(alpha: 0.15)
                : (_hovered
                    ? Colors.white.withValues(alpha: 0.06)
                    : AppTheme.backgroundSecondary),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: widget.isCurrent || _hovered
                  ? AppTheme.primaryAccent.withValues(alpha: 0.5)
                  : Colors.white.withValues(alpha: 0.06),
            ),
          ),
          child: Row(
            children: [
              // Thumbnail
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 176,
                  height: 100,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      widget.stillPath != null
                          ? Image.network(
                              '${ApiConstants.tmdbImageBaseUrl}${widget.stillPath}',
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: AppTheme.backgroundMain,
                                child: const Icon(
                                  Icons.movie_rounded,
                                  color: AppTheme.textSecondary,
                                ),
                              ),
                            )
                          : Container(
                              color: AppTheme.backgroundMain,
                              child: const Icon(
                                Icons.movie_rounded,
                                color: AppTheme.textSecondary,
                              ),
                            ),
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        color: Colors.black.withValues(
                          alpha: _hovered ? 0.35 : 0.15,
                        ),
                        child: Center(
                          child: Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: AppTheme.primaryAccent.withValues(
                                alpha: _hovered ? 1.0 : 0.85,
                              ),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.play_arrow_rounded,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 18),
              // Details
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          'Episode ${widget.epNum}',
                          style: const TextStyle(
                            color: AppTheme.primaryAccent,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        if (widget.runtime > 0) ...[
                          const SizedBox(width: 10),
                          Text(
                            '${widget.runtime} min',
                            style: const TextStyle(
                              color: AppTheme.textSecondary,
                              fontSize: 12.5,
                            ),
                          ),
                        ],
                        if (widget.isCurrent) ...[
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.primaryAccent,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Text(
                              'Last Watched',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 5),
                    Text(
                      widget.name,
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                        fontSize: 15,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (widget.overview.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(
                        widget.overview,
                        style: const TextStyle(
                          color: AppTheme.textSecondary,
                          fontSize: 13,
                          height: 1.4,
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
      ),
    );
  }
}
