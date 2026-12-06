import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/theme.dart';
import '../../models/genre.dart';
import '../../models/media_item.dart';
import '../../services/tmdb_service.dart';
import '../../widgets/shimmer_loading.dart';
import '../widgets/pc_media_card.dart';

class PcGenreMoviesScreen extends StatefulWidget {
  final Genre genre;
  final bool isMovie;

  const PcGenreMoviesScreen({
    required this.genre,
    this.isMovie = true,
    super.key,
  });

  @override
  State<PcGenreMoviesScreen> createState() => _PcGenreMoviesScreenState();
}

class _PcGenreMoviesScreenState extends State<PcGenreMoviesScreen> {
  final TmdbService _tmdbService = TmdbService();
  List<MediaItem> _items = [];
  bool _isLoading = true;
  late bool _isMovie = widget.isMovie;

  @override
  void initState() {
    super.initState();
    _fetchGenreItems();
  }

  Future<void> _fetchGenreItems() async {
    setState(() => _isLoading = true);
    try {
      final items = await _tmdbService.getByGenre(
        widget.genre.id,
        isMovie: _isMovie,
      );
      if (!mounted) return;
      setState(() {
        _items = items;
        _isLoading = false;
      });
    } catch (e) {
      debugPrint('PC Genre fetch error: $e');
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            Navigator.maybePop(context),
      },
      child: Focus(
        autofocus: true,
        child: Scaffold(
          backgroundColor: AppTheme.backgroundMain,
          body: Padding(
            padding: const EdgeInsets.fromLTRB(36, 28, 36, 0),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Top Header Bar
                Row(
                  children: [
                    TextButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.arrow_back_rounded, size: 20),
                      label: const Text('Back'),
                      style: TextButton.styleFrom(
                        foregroundColor: Colors.white,
                        backgroundColor: AppTheme.backgroundSecondary,
                        padding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 10,
                        ),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                    ),
                    const SizedBox(width: 20),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.genre.name,
                          style: Theme.of(context)
                              .textTheme
                              .displaySmall
                              ?.copyWith(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          '${_items.length} ${_isMovie ? 'movies' : 'TV shows'}',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                    const Spacer(),

                    // Movies / TV toggle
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
                          _buildToggle('Movies', _isMovie, () {
                            if (!_isMovie) {
                              setState(() => _isMovie = true);
                              _fetchGenreItems();
                            }
                          }),
                          _buildToggle('TV Shows', !_isMovie, () {
                            if (_isMovie) {
                              setState(() => _isMovie = false);
                              _fetchGenreItems();
                            }
                          }),
                        ],
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 24),

                // Grid
                Expanded(
                  child: _isLoading
                      ? const PosterGridShimmer(
                          maxCrossAxisExtent: 205,
                          childAspectRatio: 0.62,
                          crossAxisSpacing: 20,
                          mainAxisSpacing: 24,
                          padding: EdgeInsets.only(bottom: 36),
                          showLabels: true,
                        )
                      : _items.isEmpty
                          ? const Center(
                              child: Text(
                                'No titles found in this genre.',
                                style: TextStyle(color: AppTheme.textSecondary),
                              ),
                            )
                          : GridView.builder(
                              padding: const EdgeInsets.only(bottom: 36),
                              gridDelegate:
                                  const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 205,
                                childAspectRatio: 0.54,
                                crossAxisSpacing: 20,
                                mainAxisSpacing: 24,
                              ),
                              itemCount: _items.length,
                              itemBuilder: (context, index) =>
                                  PcMediaCard(item: _items[index]),
                            ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildToggle(String label, bool selected, VoidCallback onTap) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? AppTheme.primaryAccent : Colors.transparent,
            borderRadius: BorderRadius.circular(8),
          ),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? Colors.white : AppTheme.textSecondary,
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }
}
